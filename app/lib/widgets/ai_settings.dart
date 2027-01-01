import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/ai_service.dart';
import '../theme.dart';

/// Pilihan AI, kunci API, dan uji sambungan.
class AiSettings extends StatefulWidget {
  const AiSettings({super.key});
  @override
  State<AiSettings> createState() => _AiSettingsState();
}

class _AiSettingsState extends State<AiSettings> {
  late final AiService _ai = context.read<AiService>();
  late AiProvider _provider = _ai.provider;
  late String _groqModel = _ai.groqModel;
  final _key = TextEditingController();
  late final _url = TextEditingController(text: _ai.laptopUrl);
  late final _model = TextEditingController(text: _ai.laptopModel);
  bool _busy = false;
  bool _ok = false;
  String? _result;

  @override
  void dispose() {
    _key.dispose();
    _url.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _result = null;
    });
    String msg;
    var ok = true;
    try {
      await _ai.configure(provider: _provider, groqModel: _groqModel, key: _key.text, laptopUrl: _url.text, laptopModel: _model.text);
      _key.clear();
      if (_provider == AiProvider.off) {
        msg = 'Tersimpan. BOTJAH memakai jawaban bawaan.';
      } else if (!_ai.ready) {
        throw AiException(_provider == AiProvider.groq ? 'Isi kunci API Groq dulu.' : 'AI BOTJAH sedang tidak tersedia.');
      } else {
        msg = 'Berhasil! Jawaban AI: "${await _ai.test()}"';
      }
    } on AiException catch (e) {
      ok = false;
      msg = e.message;
    } catch (_) {
      ok = false;
      msg = 'Gagal menyimpan. Coba lagi.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _ok = ok;
      _result = msg;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<AiService>(), hasKey = ai.hasKey;
    const note = TextStyle(fontSize: 13, height: 1.4, color: AppColors.ink3);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (p, title, sub) in const [
          (AiProvider.bersama, 'AI BOTJAH', 'Gratis, langsung bisa dipakai. Jatahnya dibagi dengan pengguna lain'),
          (AiProvider.groq, 'Groq dengan kunci sendiri', 'Jatah gratis untukmu sendiri, perlu membuat kunci'),
          (AiProvider.laptop, 'AI di laptop', 'Paling privat, lewat Ollama di Wi-Fi yang sama'),
          (AiProvider.off, 'Jawaban bawaan', 'Tanpa internet, berdasarkan kata kunci'),
        ])
          if (p != AiProvider.bersama || ai.sharedUrl != null || _provider == p)
          _Option(key: ValueKey('ai-${p.name}'), title: title, sub: sub, selected: _provider == p, onTap: () => setState(() {
                _provider = p;
                _result = null;
              })),
        if (_provider == AiProvider.bersama) ...[
          const SizedBox(height: 8),
          const Text('Isi chat dan suara yang kamu kirim ke AI dijawab oleh Groq (AS) lewat perantara BOTJAH, yang tidak menyimpannya. Jangan menulis data pribadi.', style: note),
        ],
        if (_provider == AiProvider.groq) ...[
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('ai-key'),
            controller: _key,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            style: const TextStyle(color: AppColors.ink, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Kunci API Groq',
              hintText: hasKey ? 'Sudah tersimpan. Isi untuk mengganti' : 'gsk_...',
              suffixIcon: hasKey ? IconButton(tooltip: 'Hapus kunci', icon: const Icon(Icons.delete_outline_rounded), onPressed: _ai.forgetKey) : null,
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _groqModel,
            isExpanded: true,
            dropdownColor: AppColors.card2,
            style: const TextStyle(color: AppColors.ink, fontSize: 14),
            decoration: const InputDecoration(labelText: 'Model'),
            items: [for (final m in AiService.groqModels.entries) DropdownMenuItem(value: m.key, child: Text(m.value))],
            onChanged: (v) => _groqModel = v!,
          ),
          const SizedBox(height: 10),
          Text(
            'Buat kunci gratis di console.groq.com, menu API Keys. '
            '${kIsWeb ? 'Di browser, kunci tidak disimpan dan perlu diisi lagi setelah halaman dimuat ulang. ' : 'Kunci disimpan terenkripsi di HP ini. '}'
            'Isi chat dan suara yang kamu kirim ke AI diproses di server Groq (AS). Jangan menulis data pribadi.',
            style: note,
          ),
        ],
        if (_provider == AiProvider.laptop) ...[
          const SizedBox(height: 8),
          TextField(controller: _url, keyboardType: TextInputType.url, autocorrect: false, style: const TextStyle(color: AppColors.ink, fontSize: 14), decoration: const InputDecoration(labelText: 'Alamat')),
          const SizedBox(height: 12),
          TextField(controller: _model, autocorrect: false, style: const TextStyle(color: AppColors.ink, fontSize: 14), decoration: const InputDecoration(labelText: 'Model')),
          const SizedBox(height: 10),
          const Text('Di HP, ganti localhost dengan alamat IP laptop. Chat tidak keluar dari jaringan rumah. Suara dari BOTJAH belum bisa dijawab di mode ini.', style: note),
        ],
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(_provider == AiProvider.off ? 'Simpan' : 'Simpan dan tes'),
        ),
        if (_result != null) ...[
          const SizedBox(height: 10),
          Text(_result!, key: const ValueKey('ai-result'), style: TextStyle(fontSize: 13, height: 1.4, color: _ok ? AppColors.ok : AppColors.pink)),
        ],
      ]),
    );
  }
}

class _Option extends StatelessWidget {
  final String title, sub;
  final bool selected;
  final VoidCallback onTap;
  const _Option({super.key, required this.title, required this.sub, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 20, color: selected ? AppColors.teal : AppColors.ink3),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.ink)),
                  Text(sub, style: const TextStyle(fontSize: 13, color: AppColors.ink3)),
                ]),
              ),
            ]),
          ),
        ),
      );
}
