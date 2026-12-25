// Packs the fine twigs of oak and birch into the two pictures of Crown.h. Tools/twigs.sh runs it.
//   twigs FOLDER EDGE COLOUR NORMAL TABLE
// FOLDER holds KIND-SHEET-N.rgba, 2048 points square, for the sixteen cells named below.
//
// The first picture: brightness of the bark, where a bud sits, how soon snow lies there, cover of the bare twig.
// Snow is 1 where the first flakes stay and falls to 0 where only the deepest snow reaches, so that it grows on a
// twig without a step. The second: slopes across and up. The table has eight corners about each twig.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <string>
#include <vector>
using std::vector;
static const int S=2048;
static const char* folder;
struct Cell {const char* kind;int number;};
static const Cell cells[16]={{"oak",0},{"oak",1},{"oak",2},{"oak",5},{"oak",6},{"oak",8},{"oak",10},{"oak",15},
                             {"birch",0},{"birch",1},{"birch",3},{"birch",5},{"birch",6},{"birch",7},{"birch",10},{"birch",12}};
static vector<uint8_t> load(const Cell& c,const char* sheet) {
    std::string name=std::string(folder)+"/"+c.kind+"-"+sheet+"-"+std::to_string(c.number)+".rgba";
    vector<uint8_t> d(size_t(S)*S*4);
    FILE* f=fopen(name.c_str(),"rb");
    if(!f || fread(d.data(),1,d.size(),f)!=d.size()) {fprintf(stderr,"cannot read %s\n",name.c_str());exit(1);}
    fclose(f);
    return d;
}
// Steps to the nearest point of the mask, along lines and diagonals. Good to a tenth.
static vector<float> away(const vector<uint8_t>& mask) {
    vector<float> d(size_t(S)*S);
    for(size_t i=0;i<d.size();i++)d[i]=mask[i] ? 0.f : 1e4f;
    auto at=[&](int x,int y)->float& {return d[size_t(y)*S+x];};
    for(int y=0;y<S;y++)for(int x=0;x<S;x++) {
        float& v=at(x,y);
        if(x)v=std::min(v,at(x-1,y)+1);
        if(y) {v=std::min(v,at(x,y-1)+1);if(x)v=std::min(v,at(x-1,y-1)+1.414f);if(x<S-1)v=std::min(v,at(x+1,y-1)+1.414f);}
    }
    for(int y=S-1;y>=0;y--)for(int x=S-1;x>=0;x--) {
        float& v=at(x,y);
        if(x<S-1)v=std::min(v,at(x+1,y)+1);
        if(y<S-1) {v=std::min(v,at(x,y+1)+1);if(x)v=std::min(v,at(x-1,y+1)+1.414f);if(x<S-1)v=std::min(v,at(x+1,y+1)+1.414f);}
    }
    return d;
}
int main(int n,char** a) {
    if(n!=6)return 1;
    folder=a[1];
    const int edge=atoi(a[2]), one=edge/4, by=S/one;
    vector<uint8_t> look(size_t(edge)*edge*4), slope(size_t(edge)*edge*4);
    FILE* table=fopen(a[5],"w");
    for(int c=0;c<16;c++) {
        auto bare=load(cells[c],"bare-colour"), buds=load(cells[c],"buds-colour"), shape=load(cells[c],"bare-normal"), white=load(cells[c],"snow3-normal");
        vector<uint8_t> snow[4];
        snow[0].assign(size_t(S)*S,0);
        for(int k=1;k<4;k++) {
            const char* names[]={"","snow1-colour","snow2-colour","snow3-colour"};
            auto d=load(cells[c],names[k]);
            snow[k].assign(size_t(S)*S,0);
            // Snow is the only thing in there that is pale. What once was white stays so.
            for(size_t i=0;i<snow[k].size();i++)snow[k][i]=snow[k-1][i] || (d[i*4+3]>127 && std::min({d[i*4],d[i*4+1],d[i*4+2]})>150);
        }
        vector<float> soon(size_t(S)*S,0.f);
        for(int k=3;k>0;k--) {
            vector<uint8_t> out(snow[k].size());
            for(size_t i=0;i<out.size();i++)out[i]=!snow[k][i];
            auto in=away(snow[k-1]), rim=away(out);
            for(size_t i=0;i<soon.size();i++)if(snow[k][i]) {
                float t=snow[k-1][i] ? 0.f : std::min(1.f,in[i]>9e3f ? 1.f-std::min(1.f,rim[i]/9.f) : in[i]/(in[i]+rim[i]));
                soon[i]=std::max(snow[k-1][i] && k>1 ? 0.f : 1.f-(k-1+t)/3.f,.02f);
            }
        }
        // Eight lines that touch the twig from eight sides.
        const float pi=3.14159265f;
        float touch[8];
        for(float& t:touch)t=-1e9f;
        int left=(c%4)*one, top=(c/4)*one;
        for(int y=0;y<one;y++)for(int x=0;x<one;x++) {
            float tone=0,bud=0,when=0,cover=0,nx=0,ny=0,both=0,area=0;
            for(int v=0;v<by;v++)for(int u=0;u<by;u++) {
                size_t i=size_t(y*by+v)*S+x*by+u;
                float w=bare[i*4+3]/255.f, b=buds[i*4+3]/255.f, s=soon[i]>0 ? 1.f : 0.f;
                bool green=b>.5f && buds[i*4+1]>buds[i*4]*.86f && buds[i*4+2]<buds[i*4+1]*.75f;
                cover+=w;tone+=w*(bare[i*4]*.3f+bare[i*4+1]*.6f+bare[i*4+2]*.1f)/255.f;
                bud+=green;when+=soon[i];area+=s;
                float t=std::max(w,s);
                const auto& from=s>0 ? white : shape;
                nx+=t*(from[i*4]/127.5f-1);ny+=t*(from[i*4+1]/127.5f-1);both+=t;
            }
            float m=by*by;
            uint8_t* p=&look[(size_t(top+y)*edge+left+x)*4];
            // The brightness must not sink where only the rim of a twig falls into the point.
            p[0]=uint8_t(cover>0 ? 255*std::min(1.f,tone/cover) : 90);
            p[1]=uint8_t(255*bud/m);p[2]=uint8_t(255*when/m);p[3]=uint8_t(255*cover/m);
            uint8_t* q=&slope[(size_t(top+y)*edge+left+x)*4];
            q[0]=both>0 ? uint8_t(std::clamp(127.5f+127.5f*nx/both,0.f,255.f)) : 128;
            q[1]=both>0 ? uint8_t(std::clamp(127.5f+127.5f*ny/both,0.f,255.f)) : 128;
            q[2]=128;q[3]=255;
            if(cover+area+bud>.02f*m)for(int k=0;k<8;k++)
                touch[k]=std::max(touch[k],((x+.5f)/one)*cosf(k*pi/4)+((y+.5f)/one)*sinf(k*pi/4));
        }
        fprintf(table,"    ");
        for(int k=0;k<8;k++) {
            float s=touch[k]+.004f, t=touch[(k+1)%8]+.004f, a0=k*pi/4, a1=(k+1)*pi/4, det=cosf(a0)*sinf(a1)-sinf(a0)*cosf(a1);
            float x=(s*sinf(a1)-t*sinf(a0))/det, y=(t*cosf(a0)-s*cosf(a1))/det;
            fprintf(table,"{%.3ff,%.3ff},",std::clamp(x,0.f,1.f),std::clamp(y,0.f,1.f));
        }
        fprintf(table,"\n");
        printf("cell %d done\n",c);
    }
    fclose(table);
    FILE* f=fopen(a[3],"wb");fwrite(look.data(),1,look.size(),f);fclose(f);
    f=fopen(a[4],"wb");fwrite(slope.data(),1,slope.size(),f);fclose(f);
}
