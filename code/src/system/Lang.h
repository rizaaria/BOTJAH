#ifndef LANG_H
#define LANG_H

/// Bahasa tulisan di layar, disetel dari aplikasi. Ditulis berpasangan di tempatnya: TR("Indonesia", "English").
extern bool g_english;
#define TR(id, en) (g_english ? (en) : (id))
#endif
