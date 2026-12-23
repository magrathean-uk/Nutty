#include "pbr.hpp"
#include <dispatch/dispatch.h>
constexpr int W=8192,H=8192,UW=4608,pad=200,N=H+2*pad;
constexpr float lin=1.f/65535.f;
inline float sat(float x){return clamp(x,0.f,1.f);}
int main(int argc,char** argv){
 setvbuf(stdout,nullptr,_IOLBF,0);
 vector<U> planes[5];
 for(int c=0;c<5;c++)planes[c].resize(size_t(W)*N*(c<2?3:1));
 for(int j=0;j<2;j++)for(int c=0;c<5;c++){
  int ch=c<2?3:1;
  auto image=load16(string("panels/Oak-0")+char('3'-j)+"/Oak-0"+char('3'-j)+"-"+names[c]+"-8K.png",W,W,ch);
  copy_n(image.data()+(j?0:(W-N/2)*W*ch),(N/2)*W*ch,planes[c].data()+j*(N/2)*W*ch);
 }
 auto base=planes[0].data(),normal=planes[1].data(),disp=planes[2].data(),ao=planes[3].data(),rough=planes[4].data();
 double a=0,b=0,ay=0,by=0;
 for(int i=2*W;i<W*(N-2);i+=13){
  double dzx=(int(disp[i+1])-disp[i-1])*.5/65535.,dzy=(int(disp[i+W])-disp[i-W])*.5/65535.;
  double nx=normal[3*i]/32767.5-1,ny=normal[3*i+1]/32767.5-1,nz=normal[3*i+2]/32767.5-1;
  if(nz>.6 && fabs(dzx)<.012 && fabs(dzy)<.012){a-=dzx*nx/nz;b+=dzx*dzx;ay+=dzy*ny/nz;by+=dzy*dzy;}
 }
 float ht=clamp(float(.5*(a/b+ay/by)),24.f,164.f);
 printf("X slope %.3f Y slope %.3f reference span %.3f texels\n",a/b,ay/by,ht);
 vector<U> frame(size_t(UW)*H*3);
 auto out=frame.data();
 vector<float> dec(65536);vector<U> enc(65536);
 for(int i=0;i<=65535;i++){
  double t=i/65535.;
  dec[i]=t<.04045?t/12.92:pow((t+.055)/1.055,2.4);
  enc[i]=U(.5+65535.*(t<.0031308?t*12.92:1.055*pow(t,1./2.4)-.055));
 }
 auto srgb=enc.data();auto baseL=dec.data();
 dispatch_apply(H,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t yy){
  int y=yy+pad;
  const float lx=-.818f,ly=.46f,lz=sqrtf(1.f-lx*lx-ly*ly),inv=1.f/sqrtf(2.f+2.f*lz);
  const float sun[3]={3.65f,3.06f,2.16f},sky[3]={.52f,.609f,.705f};
  for(int u=0;u<UW;u++){
   int x=(u+1700)&8191,i=y*W+x;
   float nx=normal[3*i]*2*lin-1,ny=normal[3*i+1]*2*lin-1,nz=max(.0001f,normal[3*i+2]*2*lin-1);
   float cosine=sat(lx*nx+ly*ny+lz*nz);
   float ndh=sat((lx*nx+ly*ny+(1.f+lz)*nz)*inv);
   float z=disp[i]*lin*ht;float shadow=1;
   if(cosine>0.f){
    for(int d=2;d<=188;d+=1+(d>>3)){
     float f=(disp[(y+int(roundf(ly*-d)))*W+((x+int(roundf(lx*d)))&8191)]*lin*ht-z-.42f)/d;
     shadow=min(shadow,sat(.5f+(lz-f)*10.f));
     if(shadow==0.f)break;
    }
   }
   float vis=ao[i]*lin;
   float r=max(.1f,rough[i]*lin),a2=r*r*r*r;float gg=ndh*ndh*(a2-1.f)+1;
   float k=(r+1)*(r+1)*.125f;
   float spec=.035f*a2/(4*gg*gg*max(.01f,(nz*(1.f-k)+k)*(cosine*(1.f-k)+k)));
   float ambient=vis*(.80f+.25f*ny+.20f*nz);
   for(int c=0;c<3;c++){
    float colour=baseL[base[3*i+c]];
    float val=ambient*sky[c]*(colour+.006f)+sun[c]*cosine*shadow*(colour+spec);
    val=val/(1.f+val*.8f);
    out[(yy*UW+u)*3+c]=srgb[int(sat(val)*65535+.5f)];
   }
  }
 });
 save16(argv[1],frame.data(),UW,H,3,true);
}
