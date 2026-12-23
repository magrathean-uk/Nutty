// Contact sheets and outline checks from the actual offline results.
// Build as C++23. Link libpng, zlib and libjpeg. Run outside the game.
#include "companions.hpp"
#include <jpeglib.h>
#include <bitset>
#include <numeric>
using std::min;
using std::max;
static double sat(double t) { return max(0.,min(1.,t)); }
static u8 channel(double v) { return static_cast<u8>(max(0.,min(255.,v+.5))); }
static V3 linear(V3 v) { return {v.x*v.x/255.,v.y*v.y/255.,v.z*v.z/255.}; }
static V3 display(V3 v) { return {sqrt(v.x*255.),sqrt(v.y*255.),sqrt(v.z*255.)}; }
const V3 paper{235,234,225},ink{38,51,43};
const int bitWidth=96;
using Shape=std::bitset<bitWidth*bitWidth>;
struct Sheet {
 int w,h;
 Bytes pix;
 Sheet(int x,int y):w(x),h(y),pix(w*h*3){
  for(int i=0;i<h;i++)for(int j=0;j<w;j++)put(j,i,paper);
 }
 void put(int x,int y,V3 rgb){
  if(x<0||y<0||x>=w||y>=h)return;
  auto p=pix.data()+3*(x+w*y);
  p[0]=channel(rgb.x);p[1]=channel(rgb.y);p[2]=channel(rgb.z);
 }
 V3 at(int x,int y)const{
  auto p=pix.data()+3*(x+w*y);return {double(p[0]),double(p[1]),double(p[2])};
 }
 void label(int x,int y,int value,int scale=3){
  const int glyphs[]={0b111101101101111,0b010110010010111,0b111001111100111,0b111001111001111,
  0b101101111001001,0b111100111001111,0b111100111101111,0b111001001010010,
  0b111101111101111,0b111101111001111};
  for(int place : {100,10,1}){
   int mask=glyphs[(value/place)%10];
   for(int i=0;i<15;i++)if(mask&(1<<(14-i)))
    for(int a=0;a<scale;a++)for(int b=0;b<scale;b++)put(x+scale*(i%3)+a,y+scale*(i/3)+b,ink);
   x+=scale*4;
  }
 }
 void jpeg(const string& path,int q=93)const{
  auto f=std::fopen(path.c_str(),"wb");demand(f,"JPEG output");
  jpeg_error_mgr error{};jpeg_compress_struct c{};
  c.err=jpeg_std_error(&error);jpeg_create_compress(&c);jpeg_stdio_dest(&c,f);
  c.image_width=w;c.image_height=h;c.input_components=3;c.in_color_space=JCS_RGB;
  jpeg_set_defaults(&c);jpeg_set_quality(&c,q,TRUE);
  c.comp_info[0].h_samp_factor=c.comp_info[0].v_samp_factor=1;
  jpeg_start_compress(&c,TRUE);
  while(c.next_scanline<c.image_height){
   JSAMPROW row=const_cast<u8*>(pix.data()+3*w*c.next_scanline);jpeg_write_scanlines(&c,&row,1);
  }
  jpeg_finish_compress(&c);jpeg_destroy_compress(&c);
  demand(std::fclose(f)==0,"JPEG close");
 }
};
static void pairs(const vector<Shape>& masks,const string& path){
 auto f=stream(path);
 auto distances=stream(path.substr(0,path.size()-4)+"-pairs.csv");
 distances<<"first,second,intersection_over_union\n";
 f<<"id,nearest_outline,intersection_over_union,covered_samples\n";
 for(size_t a=0;a<masks.size();a++){
  double best=-1;int partner=-1;
  demand(masks[a].count()>0,"empty shape");
  for(size_t b=0;b<masks.size();b++)if(a!=b){
   double score=double((masks[a]&masks[b]).count())/(masks[a]|masks[b]).count();
   if(a<b)distances<<a<<","<<b<<","<<score<<"\n";
   if(score>best){best=score;partner=int(b);}
  }
  f<<a<<","<<partner<<","<<best<<","<<masks[a].count()<<"\n";
 }
 f.close();distances.close();
}
static Plate preview(const string& root,const string& name,int i) {
 auto p=Plate::read(root+"/"+name+"-"+number(i)+"/inspect.png");
 demand(p.w==1024&&p.h==1024&&p.ch==4&&p.bits==8,"unexpected proxy");
 return p;
}
static V3 colour(const Plate& p,int x,int y){
 auto k=&p.v[4*(y*p.w+x)];
 return {double(k[0]),double(k[1]),double(k[2])};
}
static V3 sample(const Plate& p,double u,double v){
 double x=(u-floor(u))*p.w-.5,y=sat(v)*(p.h-1);
 int a=int(floor(x)),b=int(floor(y));double t=x-a,f=y-b;
 auto line=[&](int j){
  return colour(p,(a+p.w)%p.w,j)*(1-t)+colour(p,(a+1+p.w)%p.w,j)*t;
 };
 return line(b)*(1-f)+line(min(b+1,p.h-1))*f;
}
static void leaves(const string& root,const string& out) {
 vector<Shape> masks(96);
 for(int family=0;family<2;family++){
  Sheet board(8*276,6*548);
  for(int n=0;n<6;n++){
   int id=family*6+n;
   auto im=preview(root,"leaf",id);
   auto full=Plate::read(root+"/leaf-"+number(id)+"/colour.png");
   demand(full.w==8192&&full.h==8192&&full.ch==4&&full.bits==8,"leaf colour");
   for(int j=0;j<8;j++){
    int row=id*8+j,x0=j%4*256,y0=j/4*512;
    int tx=j*276+10,ty=n*548+10;
    for(int y=0;y<512;y++)for(int x=0;x<256;x++){
     double alpha=im.v[4*((y+y0)*im.w+x+x0)+3]/255.;
     V3 rgb=colour(im,x0+x,y0+y);
     board.put(tx+x,ty+y,display(linear(rgb)*alpha+linear(paper)*(1-alpha)));
    }
    board.label(tx+111,ty+510,row);
    int ax=x0*8,ay=y0*8;
    auto present=[&](int x,int y){return full.v[4*((y+ay)*full.w+x+ax)+3]>=96;};
    int x1=2048,x2=0,y1=4096,y2=0;
    for(int y=0;y<4096;y++)for(int x=0;x<2048;x++)if(present(x,y)){
     x1=min(x1,x);x2=max(x2,x);y1=min(y1,y);y2=max(y2,y);
    }
    demand(x1>0&&x2<2047&&y1>0&&y2<4095&&x1<x2&&y1<y2,"cropped leaf");
    int size=max(x2-x1+1,y2-y1+1);
    for(int y=0;y<bitWidth;y++)for(int x=0;x<bitWidth;x++){
     int a=int((x1+x2+1-size)*.5+(x+.5)*size/bitWidth);
     int b=int((y1+y2+1-size)*.5+(y+.5)*size/bitWidth);
     masks[row][y*bitWidth+x]=a>=0&&a<2048&&b>=0&&b<4096&&present(a,b);
    }
   }
  }
  board.jpeg(out+(family?"/dry.jpg":"/green.jpg"));
 }
 pairs(masks,out+"/leaf-outlines.csv");
}
static void squares(const string& root,const string& out,const string& name){
 int count=name=="fur"?48:72;
 int cols=name=="fur"?8:9;
 constexpr int tile=336,pad=14;
 Sheet board(cols*(tile+pad),(count/cols)*(tile+38));
 for(int k=0;k<count;k++){
  auto im=preview(root,name,k);
  int tx=(k%cols)*(tile+pad)+pad/2,ty=(k/cols)*(tile+38)+6;
  for(int y=0;y<tile;y++)for(int x=0;x<tile;x++){
   V3 rgb{};
   for(int b=0;b<3;b++)for(int a=0;a<3;a++){
    rgb=rgb+linear(colour(im,int((x*3+a+.5)*im.w/(tile*3)),int((y*3+b+.5)*im.h/(tile*3))));
   }
   board.put(tx+x,ty+y,display(rgb*(1./9)));
  }
  board.label(tx+tile/2-17,ty+tile+8,k);
 }
 board.jpeg(out+"/"+name+"-colour.jpg");
}
using Curve=std::array<V3,6>;
static vector<Curve> curves(const string& path){
 std::ifstream file(path);demand(file.good(),"curves file");
 vector<Curve> all;string line;
 int poses=0,n=0;Curve c{};
 while(std::getline(file,line)){
  if(line.compare(0,2,"g ")==0){demand(int(all.size())==poses*1024,"guide count");poses++;}
  if(line.compare(0,2,"v ")==0){
   demand(n<6,"too many points");
   int ok=std::sscanf(line.c_str(),"v %lf %lf %lf",&c[n].x,&c[n].y,&c[n].z);demand(ok==3,"guide coordinates");n++;
  }
  if(line.compare(0,2,"l ")==0){
   demand(n==6,"short guide");all.push_back(c);n=0;
  }
 }
 demand(all.size()==5120&&poses==5&&n==0,"guide totals");
 return all;
}
static void guides(const string& root,const string& out,int count) {
 auto csv=stream(out+"/poses.csv");
 csv<<"set,root_error_m,max_length_drift_m,mean_opposite_tip_distance_mm,mean_contact_tip_distance_mm\n";
 for(int id=0;id<count;id++){
  auto all=curves(root+"/fur-"+number(id)+"/guides.obj");
  double worst=0,maxRoot=0,wind=0,press=0;
  auto length=[](const Curve& g){double r=0;for(int i=1;i<6;i++)r+=norm(g[i]-g[i-1]);return r;};
  for(int i=0;i<1024;i++){
   auto& c=all[i];double len=length(c);
   for(int j=1;j<5;j++){
    auto& g=all[i+j*1024];
    maxRoot=max(maxRoot,norm(g[0]-c[0]));
    worst=max(worst,std::abs(length(g)-len));
   }
   wind+=norm(all[i+1024][5]-all[i+2048][5]);press+=norm(c[5]-all[i+3072][5]);
  }
  demand(worst<1e-8&&maxRoot==0.&&wind>.1&&press>0,"pose test");
  csv<<id<<","<<maxRoot<<","<<worst<<","<<wind*1000/1024<<","<<press*1000/1024<<"\n";
  if(id!=5)continue;
  // Inspect one fixed group at the same scale, without interpolated hairs.
  constexpr int w=526,h=940;
  Sheet board(w*5,h+280);
  for(int st=0;st<5;st++){
   int left=w*st;
   // Bottom strip unwraps an exposed wrist patch onto axial length / radial height.
   // Use a fixed 0.03 turn centre, matching the brush patch in the job.
   int line=h+222;
   for(int y=h+8;y<h+280;y++)for(int x=3;x<w-3;x++)
    board.put(left+x,y,y<=line?V3{20,31,29}:V3{53,65,59});
   for(int i=0;i<1024;i++) {
    auto& g=all[st*1024+i];V3 p=g[0];
    double turn=std::atan2(p.x,p.z)/Tau;
    if(std::abs(turn-.03)>.093||std::abs(p.y-.062)>.016)continue;
    V3 radial=dir({p.x,0,p.z});
    for(int k=0;k<5;k++){
     for(int part=0;part<=64;part++){
      V3 v=g[k]+(g[k+1]-g[k])*(part/64.);
      int x=int(w*.5+(v.y-.062)*14900);
      int y=int(line-dot(v-p,radial)*43500);
      if(x<5||x>w-6||y<h+9||y>line+2)continue;
      for(int j=-1;j<=1;j++)board.put(left+x,y+j,k==0&&part<4?V3{157,205,184}:V3{218,116.+14*k,47.+13*k});
     }
    }
   }
   for(int y=0;y<h;y++)for(int x=3;x<w-3;x++)board.put(left+x,y,{20,31,29});
   for(int i=0;i<1024;i++){
    auto& g=all[st*1024+i];
    if(g[0].z<=0)continue;
    auto project=[](V3 p){return V3{w*.5+p.x*20500.,h*.5-(p.y-.062)*20500.,p.z};};
    double facing=sat(g[0].z/.018);
    for(int k=0;k<5;k++){
     V3 a=project(g[k]),b=project(g[k+1]);
     int steps=int(std::ceil(2*norm(b-a)));
     for(int j=0;j<steps;j++){
      double t=double(j)/steps;
      auto p=a+(b-a)*t;
      int cx=int(p.x),cy=int(p.y);
      if(cx<4||cx>=w-4||cy<0||cy>=h)continue;
      double ratio=(k+t)/5;
      V3 rgb={198+54*ratio,85+99*ratio,46+76*ratio};
      rgb=rgb*((.55+.45*facing)*(.60+.40*ratio));
      for(int yy=cy-1;yy<=cy+1;yy++)for(int xx=cx-1;xx<=cx+1;xx++){
       if(yy<0||yy>=h)continue;
       double dist=std::hypot(xx+.5-p.x,yy+.5-p.y);
       double op=sat(1.48-dist-.32*ratio);
       board.put(left+xx,yy,board.at(left+xx,yy)*(1-op)+rgb*op);
      }
     }
    }
   }
   for(int i=0;i<1024;i++){
    auto p=all[st*1024+i][0];
    if(p.z<=0)continue;
    int cx=int(w*.5+p.x*20500.),cy=int(h*.5-(p.y-.062)*20500.);
    if(cx<6||cx>w-6||cy<2||cy>h-3)continue;
    for(int x=-2;x<=2;x++)for(int y=-2;y<=2;y++)if(x*x+y*y<=5)board.put(left+cx+x,cy+y,{157,205,184});
   }
  }
  board.jpeg(out+"/poses.jpg",95);
 }
 csv.close();
}
struct Face {
 int p[3],t[3];
};
struct OakMesh {
 vector<V3> positions,normals,uv;
 vector<Face> faces;
 explicit OakMesh(const string& path){
  std::ifstream f(path);demand(bool(f),"OBJ input "+path);
  string s;V3 a;
  while(std::getline(f,s)){
   const char* p=s.c_str();
   if(s.compare(0,2,"v ")==0){
    demand(std::sscanf(p,"v %lf %lf %lf",&a.x,&a.y,&a.z)==3,"position");
    positions.push_back(a);
   } else if(s.compare(0,3,"vt ")==0){
    demand(std::sscanf(p,"vt %lf %lf",&a.x,&a.y)==2,"uv");
    uv.push_back({a.x,a.y,0});
   } else if(s.compare(0,3,"vn ")==0){
    demand(std::sscanf(p,"vn %lf %lf %lf",&a.x,&a.y,&a.z)==3,"normal");
    demand(std::abs(norm(a)-1)<2e-6,"normal length");normals.push_back(a);
   } else if(s.compare(0,2,"f ")==0){
    Face q;int n[3];
    int k=std::sscanf(p,"f %d/%d/%d %d/%d/%d %d/%d/%d",q.p,q.t,n,q.p+1,q.t+1,n+1,q.p+2,q.t+2,n+2);
    demand(k==9,"triangle");
    for(int i=0;i<3;i++){
     demand(n[i]==q.p[i]&&q.p[i]>0&&q.p[i]<=int(positions.size())&&q.t[i]>0&&q.t[i]<=int(uv.size()),"face index");
     q.p[i]--;q.t[i]--;
    }
    faces.push_back(q);
   }
  }
  demand(positions.size()>15000&&normals.size()==positions.size()&&faces.size()>45000,"junction size");
 }
};
struct View {
 int side;
 V3 front,across,up;
 vector<float> depth;
 vector<int> primitive;
 struct Hit{float u,v;};
 vector<Hit> hits;
 V3 project(V3 v)const{
  v=v-V3{.357,.081,0};
  return {side*(.5+dot(v,across)/2.025),side*(.5-dot(v,up)/2.025),dot(v,front)};
 }
 View(int size,V3 view,const OakMesh& m):side(size),front(dir(view)),across(dir(cross({0,1,0},front))),
 up(cross(front,across)),depth(size*size,-100),primitive(size*size,-1),hits(size*size){
  vector<V3> points;
  for(auto v:m.positions)points.push_back(project(v));
  for(int i=0;i<int(m.faces.size());i++){
   auto& q=m.faces[i];
   V3 a=points[q.p[0]],b=points[q.p[1]],c=points[q.p[2]],x=b-a,y=c-a;
   double det=x.x*y.y-y.x*x.y;
   if(std::abs(det)<1.e-10)continue;
   double factor=1./det;
   int x1=max(0,int(std::floor(min(a.x,min(b.x,c.x))))),x2=min(side-1,int(max(a.x,max(b.x,c.x))));
   int y1=max(0,int(std::floor(min(a.y,min(b.y,c.y))))),y2=min(side-1,int(max(a.y,max(b.y,c.y))));
   for(int j=y1;j<=y2;j++)for(int k=x1;k<=x2;k++){
    double u=k+.5-a.x,v=j+.5-a.y;
    double l=(u*y.y-v*y.x)*factor,r=(x.x*v-x.y*u)*factor;
    if(l<0||r<0||l+r>1)continue;
    double z=a.z+x.z*l+y.z*r;
    int slot=side*j+k;
    if(z>depth[slot]){depth[slot]=float(z);primitive[slot]=i;hits[slot]={float(l),float(r)};}
   }
  }
 }
 double visibility(V3 p)const{
  auto q=project(p);int n=0,count=0;
  for(int y=int(q.y)-2;y<=int(q.y)+2;y++)for(int x=int(q.x)-2;x<=int(q.x)+2;x++){
   if(x<0||y<0||x>=side||y>=side)continue;
   n++;count+=q.z+.006>=depth[x+side*y];
  }
  return n?double(count)/n:1.;
 }
};
static void draw(const OakMesh& m,const Plate& im,int id,Sheet& clay,Sheet& bark,Shape& silhouette){
 constexpr int step=470,res=step*2;
 const int slot=id%24;
 int left=(slot/4)*(step+8)+4,top=(slot%4)*(step+33)+4;
 View camera(res,V3{.24,.15,1},m),light(1024,V3{.64,.85,.41},m);
 auto lerp=[](const V3* v,const int indices[3],View::Hit hit){
  return v[indices[0]]*(1.-hit.u-hit.v)+v[indices[1]]*hit.u+v[indices[2]]*hit.v;
 };
 int clipped=0;
 for(int y=0;y<step;y++)for(int x=0;x<step;x++){
  V3 matte{},col{};
  for(int b=0;b<2;b++)for(int a=0;a<2;a++){
   int slot=(y*2+b)*res+2*x+a;
   int tri=camera.primitive[slot];
   if(tri<0){matte=matte+linear(paper);col=col+linear(paper);continue;}
   if(y==0||x==0||y==step-1||x==step-1)clipped++;
   auto& face=m.faces[tri];auto hit=camera.hits[slot];
   auto normal=dir(lerp(m.normals.data(),face.p,hit));
   auto point=lerp(m.positions.data(),face.p,hit);
   auto st=lerp(m.uv.data(),face.t,hit);
   double key=max(0.,dot(normal,light.front));
   double fill=.25+.12*normal.y+.18*max(0.,dot(normal,dir({-.9,.2,.26})));
   double scale=fill+1.25*key*light.visibility(point+normal*.004);
   V3 c=sample(im,st.x,1-st.y);
   matte=matte+linear({148,146,134})*scale;
   col=col+linear(c)*(scale*1.52);
  }
  clay.put(left+x,top+y,display(matte*.25));bark.put(left+x,top+y,display(col*.25));
 }
 demand(clipped==0,"junction clipped in proof "+number(id));
 for(int y=0;y<bitWidth;y++)for(int x=0;x<bitWidth;x++){
  int a=int((.5+(x+.5)*.5/bitWidth)*res),b=int((y+.5)*res/bitWidth);
  silhouette[y*bitWidth+x]=camera.primitive[b*res+a]>=0;
 }
 clay.label(left+step/2-18,top+step+4,id);
 bark.label(left+step/2-18,top+step+4,id);
}
static void branches(const string& root,const string& out,int count){
 vector<Shape> masks(count);
 for(int page=0;page*24<count;page++){
  Sheet clay(478*6,503*4),bark(478*6,503*4);
  for(int j=0;j<24&&j+page*24<count;j++){
   int id=j+page*24;
   OakMesh m(root+"/branch-"+number(id)+"/junction.obj");
   auto im=preview(root,"branch",id);
   draw(m,im,id,clay,bark,masks[id]);
  }
  clay.jpeg(out+"/shape-"+std::to_string(page+1)+".jpg");
  bark.jpeg(out+"/wood-"+std::to_string(page+1)+".jpg");
  std::cout<<"Page "<<page+1<<" done\n"<<std::flush;
 }
 pairs(masks,out+"/branch-outlines.csv");
}
static void growth(const string& root,const string& out,int count){
 // Average the full 32 x 32 texel blocks. Preserve fractional cover in the mean.
 constexpr int cell=256,side=8192/cell;
 struct Mask {
  vector<float> moss;
  double meanM,meanL,wrap,other;
 };
 vector<Mask> variants;
 Sheet board(9*270,8*294);
 for(int i=0;i<count;i++){
  auto im=Plate::read(root+"/branch-"+number(i)+"/traits.png");
  demand(im.w==8192&&im.h==8192&&im.bits==8&&im.ch==3,"branch traits");
  Mask entry{};entry.moss.resize(cell*cell);
  int tx=(i%9)*270+7,ty=(i/9)*294+6;
  for(int y=0;y<cell;y++){
   std::array<unsigned,cell> moss{},lichen{};
   for(int j=0;j<side;j++){
    const auto* row=im.v.data()+3*8192*(side*y+j);
    for(int x=0;x<8192;x++){
     moss[x/side]+=row[3*x+1];lichen[x/side]+=row[3*x+2];
    }
   }
   for(int x=0;x<cell;x++){
    double m=double(moss[x])/(255*side*side),l=double(lichen[x])/(255*side*side);
    entry.moss[x+cell*y]=float(m);
    entry.meanM+=m;entry.meanL+=l;
    V3 base{30,39,35},live{149,212,81},patch{204,212,238};
    board.put(tx+x,ty+y,base*(1-m-l)+live*m+patch*l);
   }
  }
  entry.meanM/=cell*cell;entry.meanL/=cell*cell;
  demand(entry.meanM>0&&entry.meanM<1&&entry.meanL>0&&entry.meanL<1,"growth mask range");
  // Compare opposite edges with the mean of all internal horizontal neighbour pairs.
  auto rgb=preview(root,"branch",i);
  for(int y=0;y<1024;y++)for(int x=0;x<1024;x++){
   auto d=colour(rgb,x,y)-colour(rgb,(x+1023)%1024,y);
   auto delta=(std::abs(d.x)+std::abs(d.y)+std::abs(d.z))/3.;
   if(!x)entry.wrap+=delta;else entry.other+=delta;
  }
  entry.wrap/=1024;entry.other/=(1024*1023);
  board.label(tx+111,ty+264,i);
  variants.push_back(std::move(entry));
 }
 auto csv=stream(out+"/growth.csv");
 csv<<"id,moss_mean_percent,lichen_mean_percent,seam_step,interior_step,closest_moss_layout,soft_iou\n";
 for(int i=0;i<count;i++){
  auto& a=variants[i];
  int nearest=-1;double peak=-1;
  for(int j=0;j<count;j++)if(i!=j){
   auto& b=variants[j];double overlap=0,extent=0;
   for(size_t k=0;k<a.moss.size();k++){
    overlap+=min(a.moss[k],b.moss[k]);extent+=max(a.moss[k],b.moss[k]);
   }
   double score=overlap/extent;
   if(score>peak){peak=score;nearest=j;}
  }
  csv<<i<<","<<100*a.meanM<<","<<100*a.meanL<<","<<a.wrap<<","<<a.other<<","<<nearest<<","<<peak<<"\n";
 }
 csv.close();
 board.jpeg(out+"/growth.jpg",96);
}
int main(int argc,char** argv) {
 try {
  demand(argc==4,"proof PATH_TO_MASTERS OUTPUT_DIR FAMILY");
  string base=argv[1],out=argv[2],job=argv[3];
  if(job=="leaf")leaves(base,out);
  else if(job=="fur"){squares(base,out,"fur");guides(base,out,48);}
  else if(job=="colour"){squares(base,out,"branch");squares(base,out,"fur");}
  else if(job=="growth")growth(base,out,72);
  else if(job=="branch")branches(base,out,72);
  else throw std::runtime_error("unknown family");
  std::cout<<"PASS "<<job<<std::endl;return 0;
 }catch(const std::exception& e){std::cerr<<e.what()<<"\n";return 2;}
}
