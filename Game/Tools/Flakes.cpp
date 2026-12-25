// A small repeating frequency band for the nearest few centimetres of bark.
// The nine full-height fields still supply colour, shape and growth. Here a
// low-cost path through the source overlap makes the tiny fissures periodic.
#include <png.h>
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdint>
#include <cstdlib>
#include <string>
#include <vector>
using namespace std;
using U = uint16_t;
constexpr int dim=4096, band=448, rowSpan=dim+band;
constexpr int originX=1220, originY=6000;
struct Raw { float x,y,l,h; };
void require(bool ok) { if (!ok) {fprintf(stderr,"Cannot prepare local oak detail.\n");exit(1);} }
static void read(vector<Raw>& out, string name, int channels) {
    auto from=getenv("OAK_SOURCES");
    string file=(from?string(from):"../Assets/Oak")+"/jolcham_oak_bark_01_"+name+"_8k.png";
    auto fp=fopen(file.c_str(),"rb");require(fp);
    auto p=png_create_read_struct(PNG_LIBPNG_VER_STRING,nullptr,nullptr,nullptr);
    require(p);
    auto info=png_create_info_struct(p);require(info);
    vector<U> row(8192*channels);
    if(setjmp(png_jmpbuf(p))) exit(1);
    png_init_io(p,fp); png_read_info(p,info);
    require(png_get_image_width(p,info)==8192 && png_get_image_height(p,info)==16384 &&
            png_get_channels(p,info)==channels && png_get_bit_depth(p,info)==16);
    png_set_swap(p); png_read_update_info(p,info);
    for(int j=-originY;j<rowSpan;j++) {
        png_read_row(p,(png_bytep)row.data(),nullptr);
        if(j<0)continue;
        Raw* dst=out.data()+j*rowSpan;
        for(int x=0;x<rowSpan;x++) {
            const U* src=&row[(x+originX)*channels];
            if(name=="diff") dst[x].l=(src[0]*.23f+src[1]*.66f+src[2]*.11f)/65535.f;
            if(name=="ao") dst[x].l*=.4f+.6f*src[0]/65535.f;
            if(name=="nor_gl") {dst[x].x=src[0]/65535.f;dst[x].y=src[1]/65535.f;}
            if(name=="disp") dst[x].h=src[0]/65535.f;
        }
    }
    png_destroy_read_struct(&p,&info,nullptr);fclose(fp);
}
static float sat(float x){return clamp(x,0.f,1.f);}
static Raw mix(Raw a,Raw b,float f) {
    return {a.x+(b.x-a.x)*f,a.y+(b.y-a.y)*f,a.l+(b.l-a.l)*f,a.h+(b.h-a.h)*f};
}
static void join(vector<Raw>& s,bool across) {
    // Along the second axis also close the cost path itself at the first row.
    const int count=across?rowSpan:dim;
    auto at=[&](int x,int y)->Raw&{return s[across?y*rowSpan+x:x*rowSpan+y];};
    vector<int> route(band*count);
    vector<float> last(band),now(band);
    constexpr int margin=16;
    for(int y=0;y<count;y++) {
        fill(now.begin(),now.end(),1.e18f);
        for(int x=margin;x<band-margin;x++) {
            if(!across && (y==0||y==count-1) && x!=band/2)continue;
            Raw a=at(x,y), b=at(x+dim,y);
            float delta=3.0f*fabs(a.l-b.l)+6.f*fabs(a.h-b.h)+.45f*(fabs(a.x-b.x)+fabs(a.y-b.y));
            int from=x;
            for(int u=x-2;u<=x+2;u++)if(last[u]+.018f*abs(x-u)<last[from]+.018f*abs(x-from))from=u;
            now[x]=last[from]+delta+.018f*abs(x-from);
            route[y*band+x]=from;
        }
        swap(now,last);
    }
    int path=min_element(last.begin(),last.end())-last.begin();
    for(int y=count-1;y>=0;y--) {
        for(int x=0;x<band;x++) {
            float w=sat(.5f+(x-path)*.07f);
            at(x,y)=mix(at(x+dim,y),at(x,y),w*w*(3.f-2.f*w));
        }
        path=route[y*band+path];
    }
}
static void blur(vector<float>& a,size_t radius) {
    constexpr size_t width=dim;
    require(radius<width && a.size()==width*width);
    vector<float> tmp(a.size());
    const size_t n=radius*2+1;
    vector<double> prefix(width+n+1,0.);
    for(int axis=0;axis<2;axis++) {
        for(size_t y=0;y<width;y++) {
            const float* source=a.data()+y*width;
            for(size_t j=0;j<width+n;j++)
                prefix[j+1]=prefix[j]+source[(j+width-radius)%width];
            for(size_t x=0;x<width;x++)
                tmp[x*width+y]=float((prefix[x+n]-prefix[x])/double(n));
        }
        a.swap(tmp);
    }
}
int main(int argc,char** argv) {
    require(argc==2);
    vector<Raw> pixels(rowSpan*rowSpan);
    read(pixels,"diff",3); read(pixels,"ao",1); read(pixels,"nor_gl",3); read(pixels,"disp",1);
    join(pixels,true);join(pixels,false);
    vector<float> lowL(dim*dim),lowH(dim*dim);
    for(int y=0;y<dim;y++)for(int x=0;x<dim;x++) {
        Raw p=pixels[y*rowSpan+x];lowL[y*dim+x]=p.l;lowH[y*dim+x]=p.h;
    }
    // Remove broad changes in exposure, moss and trunk radius from the donor.
    // The remaining band has no discontinuity even at the coarsest mip levels.
    blur(lowL,176);blur(lowL,119);
    blur(lowH,184);blur(lowH,138);
    auto fp=fopen(argv[1],"wb");require(fp);
    auto byte=[](float x){return uint8_t(255.f*sat(x)+.5f);};
    vector<uint8_t> row(dim*4);
    for(int y=0;y<dim;y++){
        for(int x=0;x<dim;x++){
            Raw p=pixels[y*rowSpan+x];int i=y*dim+x;
            float h=p.h-lowH[i];
            float neutral=max(.125f,lowL[i]);
            float v=(p.l-lowL[i])/neutral;
            row[4*x]=byte(p.x);row[4*x+1]=byte(p.y);
            row[4*x+2]=byte(.5f+.49f*v);
            row[4*x+3]=byte(.5f+1.95f*h);
        }
        require(fwrite(row.data(),1,row.size(),fp)==row.size());
    }
    require(!fclose(fp));
}
