// Dibuat oleh tools/gen_wajah.py - jangan diedit manual
#ifndef FACES_DATA_H
#define FACES_DATA_H
#include <stdint.h>

struct FaceImage { uint8_t x, y, w, h; uint32_t offset, length; };   // w == 0 -> tidak ada gambar

// 0-17  : wajah penuh, urut FaceExpressionType
// 18-35 : potongan mata berkedip untuk wajah yang sama
// 36,37 : wajah santai melirik kiri / kanan
#define FACE_BLINK_FIRST 18
#define FACE_LOOK_LEFT   36
#define FACE_LOOK_RIGHT  37
#define FACE_IMAGE_COUNT 38

extern const uint16_t  FACE_PALETTE[128];
extern const FaceImage FACE_IMAGES[FACE_IMAGE_COUNT];
extern const uint8_t   FACE_DATA[];

#endif
