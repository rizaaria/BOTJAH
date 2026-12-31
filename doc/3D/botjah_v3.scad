// ============================================================
//  BOTJAH V3 — Parametric Enclosure (Rewrite Clean)
//  OpenSCAD | Units: mm
//  PENTING: Tekan F6 (Render) bukan F5 (Preview) untuk hasil bagus
//
//  BAGIAN:
//    PART = "assembly"  → tampilkan semua (untuk preview)
//    PART = "front"     → export STL cangkang depan
//    PART = "back"      → export STL cangkang belakang
//    PART = "ear"       → export STL telinga (print 2×)
//    PART = "bracket"   → export STL braket servo (print 2×)
// ============================================================

PART = "assembly";

$fn = 80; // Kualitas kurva — turunkan ke 32 untuk preview cepat

// ── Dimensi utama ────────────────────────────────────────────
RX   = 46;    // Radius x (lebar)
RY   = 30;    // Radius y (tinggi bodi)
RZ   = 27;    // Radius z (kedalaman)
WALL = 2.5;   // Tebal dinding

// ── Split line (z-axis) ──────────────────────────────────────
// Cangkang dibagi: depan (z > -2) dan belakang (z < -2)
SPLIT_Z = -2;

// ── TFT 1.69" window ─────────────────────────────────────────
TFT_WIN_W = 40.0;
TFT_WIN_H = 32.0;
TFT_PCB_W = 43.5;
TFT_PCB_H = 35.0;
TFT_DEPTH = 5.0;   // Kedalaman di mana TFT duduk dari muka

// ── Ear geometry ─────────────────────────────────────────────
EAR_BASE  = 18;   // Lebar dasar telinga
EAR_HEIGHT= 30;   // Tinggi telinga dari pangkal
EAR_THICK = 5.5;  // Ketebalan telinga
EAR_OFFSET_X = 24; // Jarak tengah tiap telinga dari sumbu x
EAR_OFFSET_Y = RY - 3; // Posisi y (dekat atas bodi)

// ── USB-C ─────────────────────────────────────────────────────
USBC_W = 9.2;
USBC_H = 3.6;

// ── Snap fit ─────────────────────────────────────────────────
SNAP_POS = [[30, 0], [-30, 0], [0, 22], [0, -22]]; // 4 posisi snap

// ── Lubang speaker (sisi kanan) ──────────────────────────────
SPKR_ROWS = 3;
SPKR_COLS = 3;
SPKR_HOLE_R = 1.0;
SPKR_PITCH = 3.5;

// ============================================================
//  BODI OBLATE — inti semua komponen
// ============================================================
module oblate(rx=RX, ry=RY, rz=RZ) {
    scale([rx, ry, rz]) sphere(r=1);
}

// Bodi oblate berongga
module oblate_shell(rx=RX, ry=RY, rz=RZ, wall=WALL) {
    difference() {
        oblate(rx, ry, rz);
        oblate(rx-wall, ry-wall, rz-wall);
    }
}

// ============================================================
//  ROUNDED RECT helper
// ============================================================
module rrect(w, h, r=3, depth=10) {
    linear_extrude(depth, center=true)
        offset(r=r, $fn=32) offset(-r)
            square([w-2*r, h-2*r], center=true);
}

// ============================================================
//  SNAP FIT
// ============================================================
module snap_pin(h=5, r=1.4) {
    cylinder(r=r, h=h);
    translate([0, 0, h])
        cylinder(r1=r, r2=r*0.5, h=r);
}

module snap_socket(h=6, r=1.4) {
    cylinder(r=r+0.3, h=h+2);
}

// ============================================================
//  CANGKANG DEPAN (z > SPLIT_Z)
// ============================================================
module shell_front() {
    difference() {
        union() {
            // Setengah bodi depan
            intersection() {
                oblate_shell();
                translate([0, 0, (RZ + SPLIT_Z)/2 + SPLIT_Z/2])
                    cube([RX*3, RY*3, RZ - abs(SPLIT_Z)], center=true);
            }
            // Snap pins
            for (p = SNAP_POS)
                translate([p[0], p[1], SPLIT_Z])
                    snap_pin();
            // Lip / flange di garis split
            translate([0, 0, SPLIT_Z])
                difference() {
                    oblate(RX+0.2, RY+0.2, 1);
                    oblate(RX-WALL*2, RY-WALL*2, 2);
                    // Potong hanya bagian depan lip
                    translate([0, 0, -5]) cube([RX*3, RY*3, 10], center=true);
                }
        }

        // Hollow interior
        intersection() {
            oblate(RX-WALL, RY-WALL, RZ-WALL);
            translate([0, 0, 50 + SPLIT_Z])
                cube([RX*3, RY*3, 100], center=true);
        }

        // TFT window (di muka depan, z=+RZ)
        translate([0, 3, RZ - TFT_DEPTH/2])
            rrect(TFT_WIN_W, TFT_WIN_H, 3.5, TFT_DEPTH + 2);

        // TFT PCB recess (dudukan PCB sedikit lebih dalam)
        translate([0, 3, RZ - TFT_DEPTH/2 - 1.5])
            rrect(TFT_PCB_W, TFT_PCB_H, 2, 2);

        // Lubang speaker (sisi kanan, tengah-kanan)
        translate([RX + 1, 0, 3])
        rotate([0, 90, 0])
            for (row = [0:SPKR_ROWS-1])
                for (col = [0:SPKR_COLS-1])
                    translate([(col - (SPKR_COLS-1)/2) * SPKR_PITCH,
                                (row - (SPKR_ROWS-1)/2) * SPKR_PITCH, 0])
                        cylinder(r=SPKR_HOLE_R, h=WALL*2+2);

        // Lubang mic (sisi kiri, kecil)
        translate([-(RX+1), 8, 6])
        rotate([0, 90, 0])
            cylinder(r=1.2, h=WALL*2+2);
    }

    // Ear bracket bosses (dipasang di atas)
    for (ex = [-1, 1])
        translate([ex * EAR_OFFSET_X, EAR_OFFSET_Y - 4, RZ - 8])
            difference() {
                cylinder(r=4.5, h=10);
                cylinder(r=1.6, h=12); // M3 screw hole
            }
}

// ============================================================
//  CANGKANG BELAKANG (z < SPLIT_Z)
// ============================================================
module shell_back() {
    difference() {
        union() {
            // Setengah bodi belakang
            intersection() {
                oblate_shell();
                translate([0, 0, -(RZ + abs(SPLIT_Z))/2])
                    cube([RX*3, RY*3, RZ - abs(SPLIT_Z)], center=true);
            }
        }

        // Hollow interior
        intersection() {
            oblate(RX-WALL, RY-WALL, RZ-WALL);
            translate([0, 0, -50 + SPLIT_Z])
                cube([RX*3, RY*3, 100], center=true);
        }

        // Snap socket holes
        for (p = SNAP_POS)
            translate([p[0], p[1], SPLIT_Z - 1])
                snap_socket();

        // USB-C slot (bawah)
        translate([0, -RY + WALL - 0.5, -12])
        rotate([90, 0, 0])
            rrect(USBC_W, USBC_H, 1.0, WALL*2 + 2);

        // Switch kecil (sisi kanan, bawah)
        translate([RX + 1, -RY/2 + 8, -14])
        rotate([0, 90, 0])
            rrect(10, 5, 1.2, WALL*2 + 2);
    }

    // Standoff internal untuk ESP32 (M2.5)
    for (sx = [-1, 1], sy = [-1, 1])
        translate([sx * 21, sy * 11, -(RZ - WALL - 1)])
            difference() {
                cylinder(r=3, h=9);
                cylinder(r=1.35, h=11);
            }

    // Alas baterai (tray kecil di bawah)
    translate([0, -8, -(RZ - WALL)])
        linear_extrude(2)
            offset(r=3) offset(-3)
                square([52, 26], center=true);
}

// ============================================================
//  TELINGA KUCING
// ============================================================
module ear() {
    // Bentuk telinga = hull dari 3 titik (segitiga rounded)
    hull() {
        // Sudut kiri bawah
        translate([-EAR_BASE/2, 0, 0])
            cylinder(r=3, h=EAR_THICK, center=true);
        // Sudut kanan bawah
        translate([EAR_BASE/2, 0, 0])
            cylinder(r=3, h=EAR_THICK, center=true);
        // Puncak (tip) — miring sedikit ke dalam
        translate([2, 0, EAR_HEIGHT])
            sphere(r=2.5);
    }

    // Dudukan servo horn di bagian bawah
    difference() {
        cylinder(r=6, h=EAR_THICK + 3, center=true);
        cylinder(r=2.8, h=EAR_THICK + 5, center=true);
        // 4 lubang baut servo horn
        for (a = [0:90:270])
            rotate([0, 0, a])
            translate([4, 0, 0])
                cylinder(r=0.8, h=EAR_THICK + 6, center=true);
    }
}

// ============================================================
//  BRAKET SERVO (menahan servo di dalam cangkang)
// ============================================================
module servo_bracket() {
    SW = 23.4; // Servo width
    SD = 12.7; // Servo depth
    SH = 23.0; // Servo height
    BW = 2.0;  // Bracket wall

    difference() {
        // Outer
        translate([0, 0, SH/2])
            cube([SW + BW*2, SD + BW*2, SH + BW], center=true);
        // Servo cavity
        translate([0, 0, SH/2 + BW/2])
            cube([SW + 0.4, SD + 0.4, SH + 1], center=true);
        // Open top (shaft keluar)
        translate([0, 0, SH + BW])
            cylinder(r=7, h=5);
        // 2× screw hole untuk mount ke boss
        for (sx = [-1, 1])
            translate([sx * 9, 0, -1])
                cylinder(r=1.8, h=BW + 3);
    }
    // Flange tab untuk sekrup ke boss
    for (sx = [-1, 1])
        translate([sx * (SW/2 + BW + 2), 0, BW/2])
            difference() {
                cube([5, SD + BW*2, BW], center=true);
                translate([0, 0, 0]) cylinder(r=1.8, h=BW+2, center=true);
            }
}

// ============================================================
//  ASSEMBLY PREVIEW
// ============================================================
module assembly() {
    // Cangkang depan
    color([0.95, 0.93, 0.90], 0.95) shell_front();

    // Cangkang belakang
    color([0.85, 0.83, 0.80], 0.95) shell_back();

    // Telinga kiri & kanan
    color([1.0, 0.85, 0.55]) {
        translate([-EAR_OFFSET_X, EAR_OFFSET_Y, RZ - 2])
            rotate([90, 0, 0]) ear();
        translate([EAR_OFFSET_X, EAR_OFFSET_Y, RZ - 2])
            rotate([90, 0, 0]) mirror([1,0,0]) ear();
    }

    // Braket servo (kiri & kanan)
    color([0.6, 0.6, 0.65]) {
        translate([-EAR_OFFSET_X, EAR_OFFSET_Y - 6, RZ - 12])
            servo_bracket();
        translate([EAR_OFFSET_X, EAR_OFFSET_Y - 6, RZ - 12])
            servo_bracket();
    }
}

// ── Entry point ──────────────────────────────────────────────
if      (PART == "front")    shell_front();
else if (PART == "back")     shell_back();
else if (PART == "ear")      ear();
else if (PART == "bracket")  servo_bracket();
else                         assembly();
