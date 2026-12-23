#include "pbr.hpp"
#include <dispatch/dispatch.h>
constexpr int W=8192;
int main(){
 setvbuf(stdout,nullptr,_IOLBF,0);
 vector<double> lookup(65536);
 for(int i=0;i<65536;i++){
  double s=i/65535.;lookup[i]=s<.04045?s/12.92:pow((s+.055)/1.055,2.4);
 }
 double* lin=lookup.data();
 for(int v=0;v<2;v++){
  dispatch_apply(5,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t c){
   string root=string("Oak-")+char('A'+v)+"-"+names[c]+"-";
   int n=c<2?3:1;
   auto s=load16("joined/"+root+"8K.png",W,W,n);
   for(int f: {2,4}){
    int w=W/f;
    vector<U> d(w*w*n);
    string tag=to_string(8/f)+"K";
    for(int y=0;y<w;y++)for(int x=0;x<w;x++){
     double q[3]={0,0,0};
     for(int dy=0;dy<f;dy++)for(int dx=0;dx<f;dx++){
      int src=((y*f+dy)*W+(x*f+dx))*n;
      for(int ch=0;ch<n;ch++){
       U t=s[src+ch];q[ch]+=c==0?lin[t]:c==1?t/32767.5-1.:t/65535.;
      }
     }
     double len=c==1?sqrt(q[0]*q[0]+q[1]*q[1]+q[2]*q[2]):1.;
     require(len>1.e-7,"normal");
     for(int ch=0;ch<n;ch++){
      double t=q[ch]/(f*f);
      if(c==0)t=t<=.0031308?12.92*t:1.055*pow(t,1./2.4)-.055;
      if(c==1)t=(q[ch]/len+1)*.5;
      d[(y*w+x)*n+ch]=U(clamp(t,0.,1.)*65535+.5);
     }
    }
    string path="joined/"+tag+"/"+root+tag+".png";
    save16(path,d.data(),w,w,n,c==0);
    auto check=load16(path,w,w,n);require(d==check,"read after write");
    if(c==1)for(int id=0;id<w*w;id++){
     double r=0;for(int j=0;j<3;j++){double s=check[3*id+j]/32767.5-1.;r+=s*s;}
     require(abs(sqrt(r)-1.)<.00003,"normal length");
    }
    printf("verified %s\n",path.c_str());
   }
  });
 }
}
