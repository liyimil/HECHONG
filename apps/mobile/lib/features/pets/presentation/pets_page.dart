import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../../auth/auth_providers.dart';
import '../../household/data/household_repository.dart';
import '../../today/today_controller.dart';

final petsProvider = FutureProvider<List<PetDetail>>((ref) async {
  final session = await ref.watch(sessionProvider.future);
  return ref.watch(householdRepositoryProvider).listPets(session!.householdId!);
});

class PetsPage extends ConsumerWidget {
  const PetsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pets = ref.watch(petsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('宠物'),
        actions: [
          IconButton(
            tooltip: '添加宠物',
            onPressed: () => _addPet(context, ref),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: pets.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: FilledButton.icon(
            onPressed: () => ref.invalidate(petsProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('重新加载'),
          ),
        ),
        data: (items) => RefreshIndicator(
          onRefresh: () => ref.refresh(petsProvider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              for (final pet in items)
                Card(
                  child: ListTile(
                    minVerticalPadding: 14,
                    leading: const CircleAvatar(child: Icon(Icons.pets)),
                    title: Text(pet.name),
                    subtitle: Text(
                      [
                        pet.species == 'DOG' ? '狗' : '猫',
                        if (pet.weightGrams != null)
                          '${(pet.weightGrams! / 1000).toStringAsFixed(1)} kg',
                        if (pet.birthDate != null) '${pet.birthDate!.year}年出生',
                      ].join(' · '),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _editPet(context, ref, pet),
                  ),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _addPet(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('添加宠物'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String> _householdId(WidgetRef ref) async =>
      (await ref.read(sessionProvider.future))!.householdId!;

  Future<void> _addPet(BuildContext context, WidgetRef ref) async {
    final result = await _petDialog(context);
    if (result == null || !context.mounted) return;
    try {
      await ref
          .read(householdRepositoryProvider)
          .createPet(await _householdId(ref), result.name, result.species);
      ref.invalidate(petsProvider);
      ref.invalidate(todayControllerProvider);
    } on ApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _editPet(
    BuildContext context,
    WidgetRef ref,
    PetDetail pet,
  ) async {
    final result = await _petDialog(context, pet: pet);
    if (result == null || !context.mounted) return;
    try {
      final repository = ref.read(householdRepositoryProvider);
      final householdId = await _householdId(ref);
      if (result.delete) {
        await repository.deletePet(householdId, pet);
      } else {
        await repository.updatePet(
          householdId,
          pet,
          name: result.name,
          species: result.species,
          birthDate: result.birthDate,
          weightGrams: result.weightGrams,
        );
      }
      ref.invalidate(petsProvider);
      ref.invalidate(todayControllerProvider);
    } on ApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<_PetForm?> _petDialog(BuildContext context, {PetDetail? pet}) async {
    final name = TextEditingController(text: pet?.name);
    final weight = TextEditingController(
      text: pet?.weightGrams == null
          ? ''
          : (pet!.weightGrams! / 1000).toString(),
    );
    var species = pet?.species ?? 'CAT';
    var birthDate = pet?.birthDate;
    final result = await showDialog<_PetForm>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(pet == null ? '添加宠物' : '编辑${pet.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: '宠物名称'),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'CAT', label: Text('猫')),
                    ButtonSegment(value: 'DOG', label: Text('狗')),
                  ],
                  selected: {species},
                  onSelectionChanged: (value) =>
                      setDialogState(() => species = value.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: weight,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: '体重（kg，可选）'),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('出生日期（可选）'),
                  subtitle: Text(
                    birthDate == null
                        ? '未设置'
                        : birthDate!.toIso8601String().substring(0, 10),
                  ),
                  onTap: () async {
                    final selected = await showDatePicker(
                      context: context,
                      initialDate: birthDate ?? DateTime.now(),
                      firstDate: DateTime(1990),
                      lastDate: DateTime.now(),
                    );
                    if (selected != null) {
                      setDialogState(() => birthDate = selected);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            if (pet != null)
              TextButton(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: Text('删除${pet.name}？'),
                      content: const Text('历史照护记录会保留并继续可导出，但宠物将不再出现在当前班表。'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('取消'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('确认删除'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true && context.mounted) {
                    Navigator.pop(
                      dialogContext,
                      _PetForm(
                        name: pet.name,
                        species: pet.species,
                        delete: true,
                      ),
                    );
                  }
                },
                child: const Text('删除'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                final kilograms = double.tryParse(weight.text.trim());
                if (name.text.trim().isNotEmpty) {
                  Navigator.pop(
                    dialogContext,
                    _PetForm(
                      name: name.text.trim(),
                      species: species,
                      birthDate: birthDate,
                      weightGrams: kilograms == null
                          ? null
                          : (kilograms * 1000).round(),
                    ),
                  );
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    weight.dispose();
    return result;
  }
}

class _PetForm {
  const _PetForm({
    required this.name,
    required this.species,
    this.birthDate,
    this.weightGrams,
    this.delete = false,
  });
  final String name;
  final String species;
  final DateTime? birthDate;
  final int? weightGrams;
  final bool delete;
}
