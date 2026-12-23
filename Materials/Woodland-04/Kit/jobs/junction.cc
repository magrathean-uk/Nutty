#include "companions.hpp"
#include <unordered_map>
#include <numeric>
using std::min;
using std::max;
struct Tube {
 V3 a,b,axis;
 double length,r0,r1,blend;
 int id,group;
 Tube(V3 A,V3 B,double r,double R,double k,int part,int ident):a(A),b(B),axis(dir(B-A)),length(norm(B-A)),r0(r),r1(R),blend(k),id(ident),group(part){}
 double distance(V3 p)const{
  double s=max(0.,min(length,dot(p-a,axis)));
  return norm(p-a-axis*s)-(r0+(r1-r0)*s/length);
 }
};
inline double join(double a,double b,double w){double h=max(w-std::abs(a-b),0.);return min(a,b)-.25*h*h/w;}
struct Junction {
 int slot,vintage,form,habit;
 u32 seed;
 double lean,drift,alpha,base,sag,twist;
 vector<Tube> wood;
 V3 tip,elbow,anchor,farAxis;
 double stubWidth=0;
 double random(int k)const{return rng(seed,k);}
 double asym(int k)const{return 2*random(k)-1;}
 V3 point(double x,double y,double z)const{
  return {x*std::cos(alpha)-z*std::sin(alpha),y,x*std::sin(alpha)+z*std::cos(alpha)};
 }
 void segment(V3 a,V3 b,double r0,double r1,double k,int group) {
  demand(norm(b-a)>.012&&r0>0&&r1>0,"limb length");
  wood.emplace_back(a,b,r0,r1,k,group,int(wood.size()));
 }
 V3 spine(double y)const{return {lean*y+.023*std::sin(3.25*y+twist),y,drift*y+.013*std::cos(3*y+twist)};}
 explicit Junction(int i):slot(i),vintage(i/24),form((i%24)/4),habit(i%4){
  seed=hash32(0x73470231u+82919u+u32(i)*1801u);
  lean=(vintage==1?.123:vintage==2?-.060:.008)+.025*asym(5);
  drift=.063*asym(6);alpha=.26*asym(9)+.07*(habit-1.5);
  base=.279+random(17)*.039;
  sag=.06*asym(19);twist=Tau*random(20);
  anchor=spine(-.17)+point(.173,.0,.0);
  V3 start=anchor;
  double r0=.132+.022*random(3);
  double reach[]={.39,.73,.94,.83,.28,.49};
  double rise[]={.915,.644,.193,-.26,.14,.26};
  double xend=reach[form]*(.93+.13*random(11)),yend=rise[form]+sag;
  double slope[]={.135,-.155,.047,.018};
  double bend=(form>=4?.36:1.)*slope[habit];
  double side=(habit%2==0?.15:-.19)+asym(14)*.081;
  if(form>=4)side*=.5;
  int steps=form>=4?5:9;
  auto centre=[&](double t){
   double bow=4*t*(1-t);
   double x=xend*t+bow*(form==0?.048:(form==3?.059:.022));
   double y=yend*t+bend*bow+(form==3?-.105*bow:0.)+.016*std::sin(6*t)*t;
   double z=side*t*t+.04*std::sin(5*t)*t;
   return anchor+point(x,y,z);
  };
  double rad=r0;
  for(int k=1;k<=steps;k++){
   double t=k/double(steps);
   V3 end=centre(t);
   double r=r0*(1.-(form>=4?.37:.69)*t);
   segment(start,end,rad,r,k==1?.076:.014,1);
   rad=r;start=end;
  }
  tip=start;elbow=centre(.60);farAxis=wood.back().axis;stubWidth=rad;
  if(form<=3){
   double sign=(habit&1)?1.:-1.;
   V3 attach=centre(.57+.05*asym(30));
   V3 joint=attach+point(.117,.14+.042*asym(23),-.15*sign);
   V3 end=joint+point(.19+.06*asym(27),habit==1?-.21:.16+.06*asym(33),-.19*sign);
   segment(attach,joint,.062,.045,.032,2);
   segment(joint,end,.045,.021,.014,2);
   if(habit==2||habit==3){
    V3 y=centre(.79);
    segment(y,y+point(.139,.184,sign*.217),.040,.019,.019,3);
   }
   if(vintage==2){
    V3 y=centre(.37);segment(y,y+point(.084,.021,.166),.054,.032,.02,4);
   }
  }else if(form==4){
   V3 eccentric=tip+point(-.045,.049,.018);
   segment(elbow,eccentric,.092,.064,.025,2);
   if(habit>1)segment(elbow,elbow+point(.055,.146,.119),.042,.021,.019,3);
  }else{
   V3 right=dir(cross(farAxis,{0,1,0})),other=cross(farAxis,right);
   for(int t=0;t<3+habit;t++){
    double phi=Tau*(t+.11*asym(45+t))/(3+habit);
    V3 s=tip+(right*std::cos(phi)+other*std::sin(phi))*(.44*rad);
    segment(s-farAxis*.074,s+farAxis*(.045+.113*random(80+t)),.030,.017+.004*random(90+t),.011,5);
   }
  }
 }
 double trunk(V3 p)const{
  V3 d=p-spine(p.y);double a=std::atan2(d.z,d.x);
  double radius=base-.034*p.y+.013*std::cos(2*a+twist)+.008*std::sin(7*a+2*p.y)+.004*std::sin(14*a+3*p.y+twist);
  return max(std::sqrt(d.x*d.x+d.z*d.z)-radius,max(-.78-p.y,p.y-.94));
 }
 double distance(V3 p)const {
  double h=trunk(p);
  if(p.x<-.09)return h;
  double limb=2.;
  for(const auto& e:wood){
   double d=e.distance(p);
   if(form==5&&e.group==1){
    V3 v=p-tip;
    // Keep at least four grid samples across a tear to avoid isolated nodules.
    double rip=.012*std::sin(v.z*71+twist)+.010*std::sin(v.y*82);
    d=max(d,dot(v,farAxis)+rip);
   }
   limb=join(limb,d,e.blend);
  }
  // Swollen ridge underneath the shoulder.
  V3 pocket=anchor+point(.117,-.092,.0),q=p-pocket;
  double bulge=std::sqrt(q.x*q.x+q.y*q.y*.42+q.z*q.z*.67)-.117;
  h=join(h,bulge,.074);
  return join(h,limb,.061+.025*(vintage==0));
 }
 void writeAxes(const string& folder)const{
  auto f=stream(folder+"/axis.csv");
  f<<"segment,group,base_x,base_y,base_z,tip_x,tip_y,tip_z,base_radius,tip_radius,bend_weight\n";
  for(auto t:wood){
   f<<t.id<<","<<t.group<<","<<t.a.x<<","<<t.a.y<<","<<t.a.z<<","<<t.b.x<<","<<t.b.y<<","<<t.b.z<<","<<t.r0<<","<<t.r1<<","<<ease(float((norm(t.b-anchor)-.22)/.72))<<"\n";
  }
  f.close();
 }
};
struct Mesh {
 struct Tri {int i,j,k;};
 vector<V3> v;
 vector<Tri> faces;
 vector<V3> normals;
 size_t components=0;
 double volume=0,area=0;
 static uint64_t key(int a,int b){return (uint64_t(u32(min(a,b)))<<32)|u32(max(a,b));}
 void build(const Junction& tree,double pitch) {
  const V3 origin={-.54113,-.86741,-.91371};
  int w=int(std::ceil(2.13/pitch)),h=int(std::ceil(1.948/pitch)),d=int(std::ceil(1.84/pitch));
  int slice=w*h;
  auto pos=[&](int i){return origin+V3{double(i%w),double((i/w)%h),double(i/slice)}*pitch;};
  vector<double> field(size_t(w)*h*d);
#pragma omp parallel for schedule(static)
  for(int i=0;i<int(field.size());i++){
   double g=tree.distance(pos(i));
   if(std::abs(g)<.000001)g=(g<0?-.000001:.000001);
   field[i]=g;
  }
  for(int z=0;z<d;z++)for(int y=0;y<h;y++)for(int x=0;x<w;x++)
   if(x==0||x==w-1||y==0||y==h-1||z==0||z==d-1)demand(field[x+y*w+z*slice]>0,"out of bounds");
  std::unordered_map<uint64_t,int> pts;
  auto vertex=[&](int a,int b){
   auto edge=key(a,b);auto it=pts.find(edge);
   if(it!=pts.end())return it->second;
   double t=field[a]/(field[a]-field[b]);V3 p=pos(a)+(pos(b)-pos(a))*t;
   int id=int(v.size());v.push_back(p);pts[edge]=id;return id;
  };
  auto triangle=[&](int a,int b,int c,V3 outside){
   V3 face=cross(v[b]-v[a],v[c]-v[a]);demand(norm(face)>1e-16,"degenerate face");
   if(dot(face,outside)<0)std::swap(b,c);
   faces.push_back({a,b,c});
  };
  auto tet=[&](int a,int b,int c,int e){
   int in[4]={},out[4]={},n=0,m=0;
   for(int i:{a,b,c,e}){if(field[i]<0)in[n++]=i;else out[m++]=i;}
   if(n==0||m==0)return;
   V3 normal=pos(out[0])-pos(in[0]);
   if(n==1)triangle(vertex(in[0],out[0]),vertex(in[0],out[1]),vertex(in[0],out[2]),normal);
   else if(m==1)triangle(vertex(in[0],out[0]),vertex(in[1],out[0]),vertex(in[2],out[0]),normal);
   else {
    int i=vertex(in[0],out[0]),j=vertex(in[0],out[1]),k=vertex(in[1],out[1]),l=vertex(in[1],out[0]);
    triangle(i,j,k,normal);triangle(i,k,l,normal);
   }
  };
  for(int z=0;z<d-1;z++)for(int y=0;y<h-1;y++)for(int x=0;x<w-1;x++){
   int a=x+y*w+z*slice,b=a+1,c=b+w,g=c+slice,f=b+slice,e=a+slice,l=a+w,j=l+slice;
   bool sign=field[a]<0;
   if((field[b]<0)==sign && (field[c]<0)==sign && (field[l]<0)==sign && (field[e]<0)==sign && (field[f]<0)==sign && (field[g]<0)==sign && (field[j]<0)==sign)continue;
   tet(a,b,c,g);tet(a,c,l,g);tet(a,l,j,g);tet(a,j,e,g);tet(a,e,f,g);tet(a,f,b,g);
  }
 }
 void check(){
  vector<int> ids(v.size());std::iota(ids.begin(),ids.end(),0);
  auto root=[&](int i){
   while(ids[i]!=i){ids[i]=ids[ids[i]];i=ids[i];}
   return i;
  };
  normals.resize(v.size());
  std::unordered_map<uint64_t,std::pair<int,int>> edges;
  auto edge=[&](int a,int b){
   auto& e=edges[key(a,b)];e.first+=1;e.second+=(a<b?1:-1);
   int l=root(a),r=root(b);if(l!=r)ids[l]=r;
  };
  for(Tri t:faces) {
   edge(t.i,t.j);edge(t.j,t.k);edge(t.k,t.i);
   V3 a=v[t.i],b=v[t.j],c=v[t.k];auto n=cross(b-a,c-a);
   for(int i:{t.i,t.j,t.k})normals[i]=normals[i]+n;
   area+=norm(n)*.5;volume+=dot(a,n)/6;
  }
  for(auto& item:edges)demand(item.second.first==2&&item.second.second==0,"non-manifold edge");
  for(int i=0;i<int(v.size());i++){
   components+=root(i)==i;demand(norm(normals[i])>1e-15,"zero normal");
   normals[i]=dir(normals[i]);
  }
  demand(components==1,"detached fragment");
  demand(volume>.20&&volume<1.35&&area>1.8,"scale");
 }
 void write(const string& folder,const Junction& tree)const{
  auto o=stream(folder+"/junction.obj");
  o<<"# Original closed study in metres. U wraps. Two cylindrical projection regions.\n";
  o<<"mtllib junction.mtl\no oak_"<<number(tree.slot)<<"\n";
  for(auto p:v)o<<"v "<<p<<"\n";
  for(auto p:normals)o<<"vn "<<p<<"\n";
  o<<"usemtl bark\ns 1\n";
  V3 axis=dir(tree.tip-tree.anchor),a=dir(cross(axis,{0,0,1})),b=cross(axis,a);
  vector<std::array<double,2>> uv;uv.reserve(4*v.size());
  vector<std::array<int,4>> lut(v.size());
  for(size_t j=0;j<v.size();++j){
   auto p=v[j],d=p-tree.spine(p.y),e=p-tree.anchor;
   double trunk=.5+std::atan2(d.z,d.x)/Tau;
   double limb=.5+std::atan2(dot(b,e),dot(a,e))/Tau;
   double v0=(p.y+.78)/1.72,v1=.108+dot(e,axis)*.67;
   for(int k=0;k<4;k++){
    auto u=(k<2?trunk:limb)+(k&1);
    auto h=std::min(.9999,std::max(.0001,k<2?v0:v1));
    uv.push_back({u,h});lut[j][k]=int(uv.size());
    o<<"vt "<<u<<" "<<h<<"\n";
   }
  }
  for(Tri t:faces){
   V3 centre=(v[t.i]+v[t.j]+v[t.k])*(1./3.);
   int k=tree.trunk(centre)>.066?2:0;
   double lo=3,hi=-3;
   for(int i:{t.i,t.j,t.k}){double u=uv[lut[i][k]-1][0];lo=min(lo,u);hi=max(hi,u);}
   o<<"f";
   for(int i:{t.i,t.j,t.k}){
    int offset=(hi-lo>.5&&uv[lut[i][k]-1][0]<.5)?1:0;
    o<<" "<<i+1<<"/"<<lut[i][k+offset]<<"/"<<i+1;
   }
   o<<"\n";
  }
  o.close();
  auto material=stream(folder+"/junction.mtl");
  material<<"newmtl bark\nKd 1 1 1\nKs 0.04 0.04 0.04\nmap_Kd colour.png\nbump -bm 0.004 height.png\n";
  material.close();
  auto csv=stream(folder+"/mesh-check.csv");
  csv<<"variant,vintage,form,habit,vertices,faces,components,boundary_edges,area_m2,volume_m3,tip_x,tip_y,tip_z\n";
  csv<<tree.slot<<","<<tree.vintage<<","<<tree.form<<","<<tree.habit<<","<<v.size()<<","<<faces.size()<<","<<components<<",0,"<<area<<","<<volume<<","<<tree.tip.x<<","<<tree.tip.y<<","<<tree.tip.z<<"\n";
  csv.close();
 }
};
int main(int argc,char** argv) {
 try{
  demand(argc==5,"geometry FIRST COUNT PITCH_MM FOLDER");
  int start=std::stoi(argv[1]),count=std::stoi(argv[2]),mm=std::stoi(argv[3]);
  demand(start>=0&&start<72&&count>0&&count<=72-start&&(mm==18||mm==12),"range");
  for(int id=start;id<start+count;id++){
   string path=string(argv[4])+"/branch-"+number(id);
   std::cout<<"branch "<<id<<" "<<std::flush;
   Junction tree(id);
   Mesh mesh;mesh.build(tree,.001*mm);mesh.check();
   mesh.write(path,tree);tree.writeAxes(path);
   std::cout<<"PASS "<<mesh.v.size()<<" vertices, "<<mesh.faces.size()<<" faces, "<<mesh.volume<<" m3"<<std::endl;
  }
  return 0;
 }catch(const std::exception& e){std::cerr<<"FAILED "<<e.what()<<"\n";return 2;}
}
