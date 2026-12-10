import 'package:flutter/material.dart';
import '../../models/admin.dart';
import '../../repositories/admin_repository.dart';

class KelolaGuruScreen extends StatefulWidget {
  const KelolaGuruScreen({super.key});

  @override
  State<KelolaGuruScreen> createState() => _KelolaGuruScreenState();
}

class _KelolaGuruScreenState extends State<KelolaGuruScreen> {
  final _adminRepo = AdminRepository();
  List<Admin> _guruList = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadGuru();
  }

  Future<void> _loadGuru() async {
    setState(() => _isLoading = true);
    final list = await _adminRepo.getAllGuru();
    if (!mounted) return;
    setState(() {
      _guruList = list;
      _isLoading = false;
    });
  }

  void _tampilDialogForm([Admin? guru]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _GuruFormDialog(adminRepo: _adminRepo, guru: guru),
    );
    if (saved == true && mounted) {
      _loadGuru();
    }
  }

  void _hapusGuru(Admin guru) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Akun'),
        content: Text('Apakah Anda yakin ingin menghapus akun guru "${guru.username}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true && guru.idAdmin != null) {
      await _adminRepo.deleteAdmin(guru.idAdmin!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Akun guru berhasil dihapus')),
        );
        _loadGuru();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Akun Guru'),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _tampilDialogForm(),
        child: const Icon(Icons.add),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _guruList.isEmpty
              ? const Center(child: Text('Belum ada akun guru. Silakan tambah baru.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _guruList.length,
                  itemBuilder: (context, index) {
                    final guru = _guruList[index];
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.person),
                        ),
                        title: Text(guru.username),
                        subtitle: const Text('Role: Guru'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () => _tampilDialogForm(guru),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => _hapusGuru(guru),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}

class _GuruFormDialog extends StatefulWidget {
  final AdminRepository adminRepo;
  final Admin? guru;

  const _GuruFormDialog({required this.adminRepo, this.guru});

  @override
  State<_GuruFormDialog> createState() => _GuruFormDialogState();
}

class _GuruFormDialogState extends State<_GuruFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _usernameController;
  final TextEditingController _passwordController = TextEditingController();
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(text: widget.guru?.username ?? '');
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final username = _usernameController.text.trim();
    final existing = await widget.adminRepo.getAdmin(username);
    if (existing != null && existing.idAdmin != widget.guru?.idAdmin) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Username "$username" sudah digunakan.';
      });
      return;
    }

    final passwordInput = _passwordController.text.trim();
    final passwordHash = passwordInput.isNotEmpty
        ? AdminRepository.hashPassword(passwordInput)
        : widget.guru!.passwordHash;

    final newGuru = Admin(
      idAdmin: widget.guru?.idAdmin,
      username: username,
      passwordHash: passwordHash,
      role: 'guru',
    );

    if (widget.guru == null) {
      await widget.adminRepo.insertAdmin(newGuru);
    } else {
      await widget.adminRepo.updateAdmin(newGuru);
    }

    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.guru != null;
    return AlertDialog(
      title: Text(isEdit ? 'Edit Akun Guru' : 'Tambah Akun Guru'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _usernameController,
              decoration: const InputDecoration(labelText: 'Username'),
              validator: (v) => v == null || v.trim().isEmpty ? 'Wajib diisi' : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _passwordController,
              decoration: InputDecoration(
                labelText: isEdit ? 'Password Baru (opsional)' : 'Password',
                helperText: isEdit ? 'Kosongkan jika tidak ingin mengubah password' : null,
              ),
              obscureText: true,
              validator: (v) {
                if (!isEdit && (v == null || v.trim().isEmpty)) {
                  return 'Wajib diisi';
                }
                return null;
              },
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.red, fontSize: 13),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _simpan,
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Simpan'),
        ),
      ],
    );
  }
}
