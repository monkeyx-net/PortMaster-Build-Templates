// es-ktx: convert Endless Sky's images/ (PNG/JPEG) to ETC2 .ktx textures for endless-sky-ktx.patch.
//
//   es-ktx IN_IMAGES_DIR OUT_IMAGES_DIR [JOBS]
//
// One .ktx per sprite: all frames as one array texture, named "<sprite>=<@purpose>.ktx" ("=": already
// premultiplied). Alpha is premultiplied as the game's ImageBuffer does for each blend mode. Images larger
// than 250000 pixels are halved (box filter), except ui/, _menu/ (but _menu/haze) and font/, and keep
// their original size in the key/values "original_width"/"original_height". Images without
// transparency use ETC2 RGB (half the size), others ETC2 RGBA (EAC alpha). Compression: etcpak.
// font/ is skipped (the game loads the fonts as PNG). Same rules as endless-mobile's texture_tool.
#include <cstddef>
#include <cstdio>

#include "ProcessRGB.hpp"

#include <jpeglib.h>
#include <png.h>

#include <algorithm>
#include <atomic>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <map>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

using namespace std;
namespace fs = std::filesystem;

namespace {
	const uint32_t GL_RGB = 0x1907;
	const uint32_t GL_RGBA = 0x1908;
	const uint32_t ETC2_RGB = 0x9274;
	const uint32_t ETC2_RGBA = 0x9278;

	struct Image {
		int width = 0;
		int height = 0;
		vector<uint8_t> rgba;
	};

	// Same as the game's ImageFileData: purpose suffix, then blend mode and frame number.
	struct Sprite {
		string name;
		string purpose;
		char blend = '-';
		bool isJpeg = false;
		map<int, fs::path> frames;
	};

	bool ReadPNG(const fs::path &path, Image &image)
	{
		FILE *file = fopen(path.c_str(), "rb");
		if(!file)
			return false;
		png_structp png = png_create_read_struct(PNG_LIBPNG_VER_STRING, nullptr, nullptr, nullptr);
		png_infop info = png ? png_create_info_struct(png) : nullptr;
		if(!info || setjmp(png_jmpbuf(png)))
		{
			png_destroy_read_struct(&png, &info, nullptr);
			fclose(file);
			return false;
		}
		png_init_io(png, file);
		png_read_info(png, info);
		image.width = png_get_image_width(png, info);
		image.height = png_get_image_height(png, info);
		// Expand everything to 8-bit RGBA, like the game.
		png_set_expand(png);
		png_set_strip_16(png);
		png_set_gray_to_rgb(png);
		png_set_add_alpha(png, 0xFF, PNG_FILLER_AFTER);
		png_set_interlace_handling(png);
		png_read_update_info(png, info);
		image.rgba.resize(static_cast<size_t>(image.width) * image.height * 4);
		vector<png_bytep> rows(image.height);
		for(int y = 0; y < image.height; ++y)
			rows[y] = image.rgba.data() + static_cast<size_t>(y) * image.width * 4;
		png_read_image(png, rows.data());
		png_destroy_read_struct(&png, &info, nullptr);
		fclose(file);
		return true;
	}

	bool ReadJPEG(const fs::path &path, Image &image)
	{
		FILE *file = fopen(path.c_str(), "rb");
		if(!file)
			return false;
		jpeg_decompress_struct cinfo;
		jpeg_error_mgr jerr;
		cinfo.err = jpeg_std_error(&jerr);
		jpeg_create_decompress(&cinfo);
		jpeg_stdio_src(&cinfo, file);
		jpeg_read_header(&cinfo, true);
		cinfo.out_color_space = JCS_EXT_RGBA;
		jpeg_start_decompress(&cinfo);
		image.width = cinfo.output_width;
		image.height = cinfo.output_height;
		image.rgba.resize(static_cast<size_t>(image.width) * image.height * 4);
		while(cinfo.output_scanline < cinfo.output_height)
		{
			JSAMPROW row = image.rgba.data() + static_cast<size_t>(cinfo.output_scanline) * image.width * 4;
			jpeg_read_scanlines(&cinfo, &row, 1);
		}
		jpeg_finish_decompress(&cinfo);
		jpeg_destroy_decompress(&cinfo);
		fclose(file);
		return true;
	}

	// The game's Premultiply(): PNGs always, JPEGs only when additive.
	void Premultiply(Image &image, char blend, bool isJpeg)
	{
		if(blend == '=' || (isJpeg && blend != '+'))
			return;
		for(size_t i = 0; i < image.rgba.size(); i += 4)
		{
			uint8_t *p = &image.rgba[i];
			unsigned alpha = p[3];
			for(int c = 0; c < 3; ++c)
				p[c] = p[c] * alpha / 255;
			if(blend == '^' || blend == '~')
				p[3] = alpha >> 2;
			else if(blend == '+')
				p[3] = 0;
		}
	}

	Image Halve(const Image &in)
	{
		Image out;
		out.width = in.width / 2;
		out.height = in.height / 2;
		out.rgba.resize(static_cast<size_t>(out.width) * out.height * 4);
		const size_t row = static_cast<size_t>(in.width) * 4;
		for(int y = 0; y < out.height; ++y)
			for(int x = 0; x < out.width; ++x)
				for(int c = 0; c < 4; ++c)
				{
					const uint8_t *p = &in.rgba[2 * y * row + 8 * x + c];
					out.rgba[(static_cast<size_t>(y) * out.width + x) * 4 + c] = (p[0] + p[4] + p[row] + p[row + 4] + 2) / 4;
				}
		return out;
	}

	// One frame to ETC2 blocks. The texture keeps its real size in the header; the blocks cover it
	// rounded up to 4 pixels, with the edge pixels repeated.
	void Compress(const Image &image, bool alpha, vector<uint8_t> &out)
	{
		const int pw = (image.width + 3) & ~3;
		const int ph = (image.height + 3) & ~3;
		// etcpak reads 32-bit pixels as 0xAARRGGBB.
		vector<uint32_t> padded(static_cast<size_t>(pw) * ph);
		for(int y = 0; y < ph; ++y)
			for(int x = 0; x < pw; ++x)
			{
				const uint8_t *p = &image.rgba[(static_cast<size_t>(min(y, image.height - 1)) * image.width
					+ min(x, image.width - 1)) * 4];
				padded[static_cast<size_t>(y) * pw + x] = (uint32_t(p[3]) << 24) | (uint32_t(p[0]) << 16)
					| (uint32_t(p[1]) << 8) | p[2];
			}
		const uint32_t blocks = (pw / 4) * (ph / 4);
		vector<uint64_t> data(alpha ? 2 * blocks : blocks);
		if(alpha)
			CompressEtc2Rgba(padded.data(), data.data(), blocks, pw, true);
		else
			CompressEtc2Rgb(padded.data(), data.data(), blocks, pw, true);
		// etcpak's 64-bit words already hold each block's bytes in order.
		const uint8_t *bytes = reinterpret_cast<const uint8_t *>(data.data());
		out.insert(out.end(), bytes, bytes + data.size() * 8);
	}

	void Put32(string &s, uint32_t v)
	{
		s.append(reinterpret_cast<const char *>(&v), 4);
	}

	void AddKeyValue(string &kv, const string &key, const string &value)
	{
		string pair = key + '\0' + value + '\0';
		Put32(kv, pair.size());
		kv += pair;
		kv.append((4 - pair.size() % 4) % 4, '\0');
	}

	bool Convert(const Sprite &sprite, const fs::path &outDir, string &error)
	{
		vector<Image> frames;
		for(const auto &it : sprite.frames)
		{
			Image image;
			if(!(sprite.isJpeg ? ReadJPEG(it.second, image) : ReadPNG(it.second, image)))
			{
				error = "cannot read " + it.second.string();
				return false;
			}
			if(!frames.empty() && (image.width != frames[0].width || image.height != frames[0].height))
			{
				error = "frame size differs: " + it.second.string();
				return false;
			}
			Premultiply(image, sprite.blend, sprite.isJpeg);
			frames.push_back(std::move(image));
		}
		const int originalWidth = frames[0].width;
		const int originalHeight = frames[0].height;
		const string &n = sprite.name;
		const bool keepSize = (n.rfind("ui/", 0) == 0 || n.rfind("_menu/", 0) == 0) && n.rfind("_menu/haze", 0) != 0;
		if(!keepSize && originalWidth * originalHeight > 250000 && originalWidth >= 2 && originalHeight >= 2)
			for(Image &image : frames)
				image = Halve(image);

		bool alpha = false;
		for(const Image &image : frames)
			for(size_t i = 3; i < image.rgba.size() && !alpha; i += 4)
				alpha = image.rgba[i] != 255;

		vector<uint8_t> data;
		for(const Image &image : frames)
			Compress(image, alpha, data);

		string kv;
		AddKeyValue(kv, "original_width", to_string(originalWidth));
		AddKeyValue(kv, "original_height", to_string(originalHeight));
		string header("\xABKTX 11\xBB\r\n\x1A\n", 12);
		Put32(header, 0x04030201);
		Put32(header, 0);                      // glType (compressed)
		Put32(header, 1);                      // glTypeSize
		Put32(header, 0);                      // glFormat (compressed)
		Put32(header, alpha ? ETC2_RGBA : ETC2_RGB);
		Put32(header, alpha ? GL_RGBA : GL_RGB);
		Put32(header, frames[0].width);
		Put32(header, frames[0].height);
		Put32(header, 0);                      // depth
		Put32(header, frames.size() > 1 ? frames.size() : 0);
		Put32(header, 1);                      // faces
		Put32(header, 1);                      // mipmap levels
		Put32(header, kv.size());

		const fs::path out = outDir / (sprite.name + "=" + sprite.purpose + ".ktx");
		fs::create_directories(out.parent_path());
		ofstream file(out, ios::binary);
		file << header << kv;
		string size;
		Put32(size, data.size());
		file << size;
		file.write(reinterpret_cast<const char *>(data.data()), data.size());
		if(!file)
		{
			error = "cannot write " + out.string();
			return false;
		}
		return true;
	}

	bool IsBlend(char c)
	{
		return c == '-' || c == '+' || c == '~' || c == '^' || c == '=';
	}
}



int main(int argc, char **argv)
{
	if(argc < 3)
	{
		cerr << "usage: es-ktx IN_IMAGES_DIR OUT_IMAGES_DIR [JOBS]\n";
		return 2;
	}
	const fs::path in = argv[1];
	const fs::path outDir = argv[2];
	const unsigned jobs = argc > 3 ? max(1, atoi(argv[3])) : max(1u, thread::hardware_concurrency());

	map<pair<string, string>, Sprite> sprites;
	for(const auto &entry : fs::recursive_directory_iterator(in))
	{
		if(!entry.is_regular_file())
			continue;
		string ext = entry.path().extension().string();
		transform(ext.begin(), ext.end(), ext.begin(), ::tolower);
		const bool isJpeg = (ext == ".jpg" || ext == ".jpeg" || ext == ".jpe");
		if(!isJpeg && ext != ".png")
			continue;
		const fs::path rel = fs::relative(entry.path(), in);
		if(rel.begin()->string() == "font")
			continue;
		string name = (rel.parent_path() / rel.stem()).generic_string();
		string purpose;
		for(const char *p : {"@2x", "@1x", "@sw"})
			if(name.size() > 3 && name.compare(name.size() - 3, 3, p) == 0)
			{
				purpose = p + purpose;
				name.resize(name.size() - 3);
			}
		char blend = '-';
		int frame = 0;
		size_t start = name.size();
		while(start > 0 && isdigit(static_cast<unsigned char>(name[start - 1])))
			--start;
		if(start > 0 && IsBlend(name[start - 1]))
		{
			frame = atoi(name.c_str() + start);
			blend = name[start - 1];
			name.resize(start - 1);
		}
		Sprite &sprite = sprites[{name, purpose}];
		sprite.name = name;
		sprite.purpose = purpose;
		sprite.blend = blend;
		sprite.isJpeg = isJpeg;
		sprite.frames[frame] = entry.path();
	}

	vector<const Sprite *> list;
	for(const auto &it : sprites)
		list.push_back(&it.second);
	atomic<size_t> next{0};
	atomic<int> failed{0};
	mutex logMutex;
	vector<thread> threads;
	for(unsigned t = 0; t < jobs; ++t)
		threads.emplace_back([&]() {
			for(size_t i; (i = next++) < list.size(); )
			{
				string error;
				if(!Convert(*list[i], outDir, error))
				{
					lock_guard<mutex> lock(logMutex);
					cerr << "es-ktx: " << list[i]->name << list[i]->purpose << ": " << error << '\n';
					++failed;
				}
			}
		});
	for(thread &t : threads)
		t.join();
	// Sprites that failed are left to the caller (build.sh copies their PNG/JPEG instead).
	cout << "es-ktx: " << list.size() - failed << " textures written, " << failed << " failed\n";
	return 0;
}
