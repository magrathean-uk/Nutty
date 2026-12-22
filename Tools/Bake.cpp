// Converts the continuous 8K master strip to the two prototype Metal textures.
// Work on eight rows at a time. Keep base colour linear during the reduction.
#include <png.h>
#include <array>
#include <cstdlib>
#include <cstdint>
#include <cmath>
#include <cstring>
#include <vector>
#include <algorithm>
#include <string>
using namespace std;
using U=uint16_t;
constexpr int W=8192,D=1024,N=D*D;
void check(bool ok){ if(!ok) {fprintf(stderr,"Invalid source or short write\n");exit(1);} }
struct Input{
    FILE* fp;
    png_structp p;
    png_infop info;
    vector<U> row;
    Input(string file, int channels): row(8*W*channels) {
        fp=fopen(file.c_str(),"rb");
        if(!fp){fprintf(stderr,"Missing %s\n",file.c_str());exit(1);}
        p=png_create_read_struct(PNG_LIBPNG_VER_STRING,nullptr,nullptr,nullptr);
        info=png_create_info_struct(p); if(setjmp(png_jmpbuf(p))) exit(1);
        png_init_io(p,fp);png_read_info(p,info);
        check(png_get_image_width(p,info)==W && png_get_image_height(p,info)==W && png_get_channels(p,info)==channels && png_get_bit_depth(p,info)==16);
        png_set_swap(p);png_read_update_info(p,info);
    }
    U* next(){
        if(setjmp(png_jmpbuf(p)))exit(1);
        for(int i=0;i<8;i++)png_read_row(p,(png_bytep)(row.data()+i*row.size()/8),nullptr);
        return row.data();
    }
    ~Input(){png_destroy_read_struct(&p,&info,nullptr);fclose(fp);}
};
int main(int argc,char**argv){
    if(argc!=2)return 1;
    string tmp=argv[1];
    auto file=[&](string n){auto f=fopen((tmp+"/"+n).c_str(),"wb");check(f);return f;};
    auto col=file("Bark.rgb"),grain=file("Grain.rgb"),height=file("height.raw");
    vector<float> linear(65536);
    for(int i=0;i<65536;i++){double u=i/65535.;linear[i]=u<=.04045?u/12.92:pow((u+.055)/1.055,2.4);}
    auto byte=[](double f){return uint8_t(255*clamp(f,0.,1.)+.5);};
    for(int t=9;t>0;--t){
        string id="Oak-0"+to_string(t),pre="../Materials/Climb-8K/"+id+"/"+id+"-";
        Input al(pre+"diff-8K.png",3),no(pre+"nor_gl-8K.png",3),ht(pre+"disp-8K.png",1),oc(pre+"ao-8K.png",1);
        vector<uint8_t> colour(3*N),data(3*N);
        vector<unsigned> z(256*256);
        for(int y=0;y<D;y++){
            auto a=al.next(),b=no.next(),h=ht.next(),o=oc.next();
            for(int x=0;x<D;x++){
                double r=0,g=0,v=0,q=0;int nx=0,ny=0,nz=0;
                for(int u=0;u<8;u++)for(int j=0;j<8;j++){
                    int i=u*W+x*8+j;
                    double ao=.3+.7*o[i]/65535.;
                    r+=linear[a[i*3]]*ao;g+=linear[a[i*3+1]]*ao;v+=linear[a[i*3+2]]*ao;
                    nx+=int(b[i*3])-32768;ny+=int(b[i*3+1])-32768;nz+=int(b[i*3+2])-32768;
                    q+=h[i];
                }
                int i=(y*D+x)*3;
                auto srgb=[&](double a){return byte(a<=.0031308*64?12.92*a/64:1.055*pow(a/64,1./2.4)-.055);};
                colour[i]=srgb(r);colour[i+1]=srgb(g);colour[i+2]=srgb(v);
                double len=sqrt(double(nx)*nx+double(ny)*ny+double(nz)*nz+1.);
                data[i]=byte(.5+.5*nx/len);data[i+1]=byte(.5+.5*ny/len);data[i+2]=byte(q/(64*65535.));
                z[(y/4)*256+x/4]+=unsigned(q);
            }
        }
        for(auto d:z)check(fputc(byte(double(d)/(65535.*1024)),height)!=EOF);
        check(fwrite(colour.data(),1,3*N,col)==3*N && fwrite(data.data(),1,3*N,grain)==3*N);
        printf("baked %s\n",id.c_str());fflush(stdout);
    }
    check(!fclose(col) && !fclose(grain) && !fclose(height));
}
