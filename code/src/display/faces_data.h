// Dibuat oleh tools/gen_wajah.py - jangan diedit manual
#ifndef FACES_DATA_H
#define FACES_DATA_H
#include <stdint.h>

struct FaceImage { uint8_t x, y, w, h; uint32_t offset, length; };   // w == 0 -> tidak ada gambar

// 0-18  : wajah penuh, urut FaceExpressionType
// 19-37 : potongan mata berkedip untuk wajah yang sama
// 38,39 : wajah santai melirik kiri / kanan
#define FACE_BLINK_FIRST 19
#define FACE_LOOK_LEFT   38
#define FACE_LOOK_RIGHT  39
#define FACE_IMAGE_COUNT 40

extern const uint16_t  FACE_PALETTE[128];
extern const FaceImage FACE_IMAGES[FACE_IMAGE_COUNT];
extern const uint8_t   FACE_DATA[];

#endif
