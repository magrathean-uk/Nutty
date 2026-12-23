// Make a 2K inspection-only resource by retaining the existing mip levels.
// No lossy transcode. Requires the project's 4K 2D ASTC 4x4 KTX1 layout.
#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <vector>
#include <cstdlib>
#include <algorithm>

void require(bool ok) {
    if (!ok) { std::fprintf(stderr,"Invalid KTX asset or output file\n");std::exit(1); }
}
int main(int argc,char** argv) {
    require(argc==3);
    auto fd = std::fopen(argv[1],"rb");
    require(fd);
    unsigned char id[12]{};
    uint32_t header[13]{};
    require(std::fread(id,1,12,fd)==12 && !std::memcmp(id,"\xabKTX 11\xbb\r\n\x1a\n",12));
    require(std::fread(header,4,13,fd)==13);
    require(header[0]==0x04030201 && header[1]==0 && header[3]==0 && header[4]==0x93b0);
    require(header[6]==4096 && header[7]==4096 && !header[8] && !header[9]);
    require(header[10]==1 && header[11]==13 && header[12]<65536);
    std::vector<unsigned char> data(header[12]);
    require(std::fread(data.data(),1,data.size(),fd)==data.size());
    for(int level=0;level<13;level++) {
        uint32_t bytes=0;
        int blocks=((4096>>level)+3)/4;
        require(std::fread(&bytes,4,1,fd)==1 && bytes==16u*blocks*blocks);
        if (!level) {require(!std::fseek(fd,bytes,SEEK_CUR));continue;}
        auto offset=data.size();
        data.resize(offset+4+bytes);
        std::memcpy(data.data()+offset,&bytes,4);
        require(std::fread(data.data()+offset+4,1,bytes,fd)==bytes);
    }
    require(std::fgetc(fd)==EOF && !std::fclose(fd));
    auto out=std::fopen(argv[2],"wbx");
    require(out);
    header[6]=header[7]=2048;
    header[11]=12;
    require(std::fwrite(id,1,12,out)==12 && std::fwrite(header,4,13,out)==13);
    require(std::fwrite(data.data(),1,data.size(),out)==data.size() && !std::fclose(out));
    std::printf("Retained 12 existing mips, %zu bytes\n",64+data.size());
}
