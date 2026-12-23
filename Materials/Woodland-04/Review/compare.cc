// Compare the small, independently encoded CPU and GPU colour/coverage views.
// Run once for each pair of roots that contains matching FAMILY-### directories.
#include "plates.hpp"
int main(int argc,char** argv) {
 try{
  demand(argc==3,"compare LOCAL_ROOT RETURNED_ROOT");
  std::cout<<"family,id,pixels,changed_pixels,changed_channels,max_difference,absolute_error\n";
  for(string family:{"fur","leaf","branch"}){
   int count=family=="leaf"?12:(family=="fur"?48:72);
   for(int i=0;i<count;i++){
    string file="/"+family+"-"+number(i)+"/inspect.png";
    auto a=Plate::read(string(argv[1])+file);
    auto b=Plate::read(string(argv[2])+file);
    for(auto im:{&a,&b})demand(im->w==1024&&im->h==1024&&im->bits==8&&im->ch==4,"format");
    int pixels=0,channels=0,maximum=0;
    uint64_t total=0;
    for(int k=0;k<a.w*a.h;k++){
     bool changed=false;
     for(int j=0;j<4;j++){
      int d=std::abs(int(a.v[k*4+j])-int(b.v[k*4+j]));
      maximum=std::max(maximum,d);total+=d;channels+=d>0;
      changed=changed||d>0;
     }
     pixels+=changed;
    }
    std::cout<<family<<","<<i<<","<<a.w*a.h<<","<<pixels<<","<<channels<<","<<maximum<<","<<total<<"\n";
   }
  }
 }catch(const std::exception& e){std::cerr<<e.what()<<"\n";return 2;}
 return 0;
}
