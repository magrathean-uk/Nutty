#pragma once
#include "fields.cuh"
// Asset-space coordinates are metres. +Y points from the wrist towards the elbow.
struct V3 {
 double x,y,z;
 V3 operator+(V3 b)const{return {x+b.x,y+b.y,z+b.z};}
 V3 operator-(V3 b)const{return {x-b.x,y-b.y,z-b.z};}
 V3 operator*(double s)const{return {x*s,y*s,z*s};}
};
inline double dot(V3 a,V3 b){return a.x*b.x+a.y*b.y+a.z*b.z;}
inline V3 cross(V3 a,V3 b){return {a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};}
inline double norm(V3 a){return std::sqrt(dot(a,a));}
inline V3 dir(V3 v){return v*(1./std::max(1.e-15,norm(v)));}
inline std::ostream& operator<<(std::ostream& s,V3 v){return s<<v.x<<" "<<v.y<<" "<<v.z;}
inline std::ofstream stream(const string& path){
 std::ofstream file;file.exceptions(std::ios::badbit|std::ios::failbit);file.open(path);
 file<<std::fixed<<std::setprecision(9);return file;
}
inline void furGuides(const Batch& p,const string& dirName){
 auto obj=stream(dirName+"/guides.obj"),csv=stream(dirName+"/roots.csv");
 csv<<"guide,u,v,root_x_m,root_y_m,root_z_m,length_m,stiffness,side,exposure\n";
 obj<<"# Asset-space comparison. Render one group at a time. Metres.\n";
 const char* names[]={"rest","gust_left","gust_right","brush","release"};
 double longest=0,maxErr=0,meanSweep=0,shortened=0;
 constexpr int side=32,segments=5;
 int base=1,presses=0;
 for(int state=0;state<5;state++){
  obj<<"g "<<names[state]<<"\n";
  for(int i=0;i<side*side;i++){
   float u=(i%side+.13f+.74f*rng(p.seed,i*3))/side;
   float v=(i/side+.13f+.74f*rng(p.seed,i*3+1))/side;
   auto g=groom(p,u,v);
   double a=Tau*u;
   V3 outward={std::sin(a),0,std::cos(a)},forward={0,1,0},across={std::cos(a),0,-std::sin(a)};
   V3 root=outward*(.012+.007*ease(v/.64f))+forward*(v*.112);
   double extent=g.length*1e-6;
   double exposure=.15+.85*std::max(0.,outward.z);
   if(state==0)csv<<i<<","<<u<<","<<v<<","<<root.x<<","<<root.y<<","<<root.z<<","<<extent<<","<<g.stiff<<","<<g.side<<","<<exposure<<"\n";
   double pressure=ease((.13f-std::abs(periodic(u-.03f)))/.055f)*ease((.34f-std::abs(v-.56f))/.13f);
   auto trace=[&](int st,bool emit){
    double load=pressure*(st==3?1.:(st==4?.24:0.));
    double breeze=st==1?-.91:(st==2?.91:0.);
    V3 x=root;
    if(emit)obj<<"v "<<x<<"\n";
    double sum=0;
    for(int k=0;k<segments;k++){
     double t=(k+.5)/segments;
     double lateral=g.side+exposure*breeze*(1.-g.stiff*.83)*t*t+load*.54*t;
     double lift=(.36+.11*g.tuft-.155*t)*(1.-.94*load);
     V3 dx=dir(forward+outward*lift+across*lateral)*(extent/segments);
     x=x+dx;sum+=norm(dx);
     demand(dot(x-root,outward)>=-1e-8,"strand through reference skin");
     if(emit)obj<<"v "<<x<<"\n";
    }
    maxErr=std::max(maxErr,std::abs(sum-extent));longest=std::max(longest,extent);
    return x;
   };
   V3 tip=trace(state,true);
   if(state==1)meanSweep+=dot(trace(2,false)-tip,across)/(side*side);
   if(state==3&&pressure>.9){shortened+=dot(trace(0,false)-tip,outward);presses++;}
   obj<<"l";for(int k=0;k<=segments;k++)obj<<" "<<base+k;obj<<"\n";base+=segments+1;
  }
 }
 demand(maxErr<1e-10&&longest<.016&&meanSweep>.0001&&presses>0&&shortened>0,"groom controls");
 csv.close();obj.close();
 auto info=stream(dirName+"/guide-check.csv");
 info<<"roots,poses,longest_m,mean_wind_separation_m,pressed_guides,mean_compression_m,max_length_error_m\n";
 info<<side*side<<",5,"<<longest<<","<<meanSweep<<","<<presses<<","<<shortened/presses<<","<<maxErr<<"\n";info.close();
}
inline void leafGuides(const Batch& p,const string& dirName){
 auto csv=stream(dirName+"/leaves.csv"),geo=stream(dirName+"/blades.obj");
 csv<<"leaf,source,donor,anchor_u,anchor_v,width_u,height_v,twist,flex,dry,tone,arch,lobe,wave\n";
 auto mat=stream(dirName+"/blades.mtl");
 mat<<"newmtl leaf\nKd 1 1 1\nKs 0.025 0.025 0.025\nmap_Kd colour.png\nmap_d -imfchan m colour.png\n";
 mat.close();geo<<"mtllib blades.mtl\n";
 bool old=p.id>=6;int base=1;
 for(int j=0;j<8;j++){
  auto l=p.blades[j];auto b=p.boxes[l.donor];
  float a=old?1.f-float(b.base-b.y)/(b.h-1):float(b.base-b.x)/(b.w-1);
  float rootU=(j%4+.5f+l.width*(a-.5f))*.25f;
  float rootV=(j/4+.5f+.5f*l.height)*.5f;
  csv<<p.id*8+j<<","<<(old?"LeafSet012":"LeafSet016")<<","<<l.donor<<","<<rootU<<","<<rootV<<","<<l.width*.25f<<","<<l.height*.5f<<","<<l.twist<<","<<l.flex<<","<<l.dry<<","<<l.tone<<","<<l.arch<<","<<l.lobe<<","<<l.wave<<"\n";
  geo<<"o leaf_"<<number(p.id*8+j)<<"\nusemtl leaf\n";
  constexpr int cols=10,rows=16;
  double len=.075+.055*rng(p.seed,j+118),width=len*.5*l.width/l.height;
  for(int y=-1;y<=rows;y++)for(int x=0;x<=cols;x++){
   // Duplicate a small empty margin around the scan. The second row centre vertex
   // lies at the measured petiole, including the sideways older leaves.
   // Cover a warped blade up to the outermost 99% of its slot.
   double margin=(.995/l.width-1)*.5;
   double s=x<=cols/2?(-margin+(a+margin)*2*x/cols):(a+(1.+margin-a)*(2*x-cols)/cols);
   double up=y<0?-.006:1.012*double(y)/rows;
   double fromBase=up*len,across=(s-a)*width;
   double fold=(std::abs(s-.5)-std::abs(a-.5))*.15*width*(.3+.7*up);
   double curl=len*(.028+.134*l.dry)*up*up;
   double twist=up*l.twist;
   double h=fold+curl+std::sin(twist)*across;
   geo<<"v "<<std::cos(twist)*across<<" "<<fromBase<<" "<<h<<"\n";
   geo<<"vt "<<rootU+(s-a)*l.width*.25<<" "<<1.-rootV+up*l.height*.5<<"\n";
  }
  for(int y=0;y<=rows;y++)for(int x=0;x<cols;x++){
   int i=base+y*(cols+1)+x;
   geo<<"f";for(int k:{i,i+1,i+cols+2,i+cols+1})geo<<" "<<k<<"/"<<k;geo<<"\n";
  }
  base+=(cols+1)*(rows+2);
 }
 geo.close();csv.close();
}
