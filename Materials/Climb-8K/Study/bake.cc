#include "material.hpp"
#include <dispatch/dispatch.h>
#include <fstream>
#include <sys/stat.h>
int main(int argc,char** argv){
 setvbuf(stdout,nullptr,_IOLBF,0);
 const string input="incoming/fields/";
 vector<Site> sites(Tiles);
 auto config=fopen((input+"sites.bin").c_str(),"rb");require(config&&fread(sites.data(),sizeof(Site),Tiles,config)==Tiles&&fclose(config)==0,"configuration");
 auto s=sites.data();
 auto scan=readOak("Assets/Oak");
 auto p=scan.data();vector<U> b(size_t(N)*9),packed(N);auto out=b.data(); auto paint=packed.data();
 ifstream digests(input+"bakes.sha256");
 vector<CP> previous;
 for(int t=0;t<D;t++){
  string id=tag(t),expected,name;
  digests>>expected>>name;require(expected.size()==64&&name==id+".raw","AIRR digest missing");
  auto map=load16(input+id+".png",W,W+2,3);
  auto z=(CP*)map.data();
  require(!t||!memcmp(previous.data(),z+N,sizeof(CP)*2*W),"broken shared margin");
  previous.assign(z,z+2*W);
  if(argc>1 && t<atoi(argv[1]))continue;
  for(int i=0;i<W*(W+2);i++)require(z[i].a<Tiles&&z[i].b<Tiles,"donor");
  int y0=(D-t-1)*W;
  dispatch_apply(128,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t batch){
    for(int i=batch*(N/128);i<(batch+1)*(N/128);i++){
     project(z,s,p,i%W,y0+i/W,i,out);
     paint[i]=U((mask(z[i+W].z)+128)*257);
    }
  });
  string result="raw/"+id+".txt";
  string cmd="/sbin/sha256sum > "+result;
  auto fp=popen(cmd.c_str(),"w");require(fp&&fwrite(b.data(),sizeof(U),b.size(),fp)==b.size()&&pclose(fp)==0,"raw hash");
  string actual;ifstream(result)>>actual;
  printf("section %d %s expected %s\n",t+1,actual.c_str(),expected.c_str());
  require(actual==expected,"nonidentical reconstruction");
  string dir="panels/"+id+"/";mkdir(dir.c_str(),0700);
  dispatch_apply(6,dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0),^(size_t c){
    string path=dir+id+"-"+(c==5?"growth":names[c])+"-8K.png";
    int idx=c<2?3*c:4+c;
    save16(path,c==5?paint:out+idx*N,W,W,c<2?3:1,c==0);
  });
  puts("encoded six maps");
 }
 puts("All stored cuts match through two guard rows.");
}
