
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MiriamHabitApp());
}

class Habit {
  String id;
  String name;
  String category;
  List<String> completedDates;

  Habit({
    required this.id,
    required this.name,
    required this.category,
    List<String>? completedDates,
  }) : completedDates = completedDates ?? [];

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'completedDates': completedDates,
  };

  factory Habit.fromJson(Map<String, dynamic> json) {
    return Habit(
      id: json['id'],
      name: json['name'],
      category: json['category'],
      completedDates: List<String>.from(json['completedDates'] ?? []),
    );
  }
}

class MiriamHabitApp extends StatelessWidget {
  const MiriamHabitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Miriam Habit Tracker',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF8F5EF),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF52745B),
        ),
      ),
      home: const HabitHomePage(),
    );
  }
}

class HabitHomePage extends StatefulWidget {
  const HabitHomePage({super.key});

  @override
  State<HabitHomePage> createState() => _HabitHomePageState();
}

class _HabitHomePageState extends State<HabitHomePage> {
  List<Habit> habits = [];
  bool loading = true;

  final Color green = const Color(0xFF52745B);
  final Color cream = const Color(0xFFF0E9DC);

  String get today => dateKey(DateTime.now());

  String dateKey(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    loadHabits();
  }

  Future<void> loadHabits() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('miriam_habits');

    if (saved != null) {
      final List data = jsonDecode(saved);
      habits = data.map((e) => Habit.fromJson(e)).toList();
    } else {
      habits = [
        Habit(id: '1', name: 'Drink Water', category: 'Health'),
        Habit(id: '2', name: 'Daily Exercise', category: 'Fitness'),
        Habit(id: '3', name: 'Read Books', category: 'Study'),
        Habit(id: '4', name: 'Morning Walk', category: 'Fitness'),
      ];
      await saveHabits();
    }

    if (mounted) {
      setState(() => loading = false);
    }
  }

  Future<void> saveHabits() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'miriam_habits',
      jsonEncode(habits.map((e) => e.toJson()).toList()),
    );
  }

  bool isCompleted(Habit habit) {
    return habit.completedDates.contains(today);
  }

  int get completedCount =>
      habits.where((habit) => isCompleted(habit)).length;

  double get progress =>
      habits.isEmpty ? 0 : completedCount / habits.length;

  int streak(Habit habit) {
    int count = 0;
    DateTime date = DateTime.now();

    while (habit.completedDates.contains(dateKey(date))) {
      count++;
      date = date.subtract(const Duration(days: 1));
    }

    return count;
  }

  Future<void> toggleHabit(Habit habit) async {
    setState(() {
      if (isCompleted(habit)) {
        habit.completedDates.remove(today);
      } else {
        habit.completedDates.add(today);
      }
    });
    await saveHabits();
  }

  Future<void> showHabitDialog({Habit? habit}) async {
    final nameController = TextEditingController(text: habit?.name ?? '');
    String category = habit?.category ?? 'Health';

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFFFFFCF6),
              title: Text(habit == null ? 'Add New Habit' : 'Edit Habit'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Habit Name',
                      hintText: 'Enter habit name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: category,
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      border: OutlineInputBorder(),
                    ),
                    items: ['Health', 'Fitness', 'Study', 'Personal']
                        .map((e) => DropdownMenuItem(
                              value: e,
                              child: Text(e),
                            ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => category = value);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    final name = nameController.text.trim();
                    if (name.isEmpty) return;

                    final duplicate = habits.any((h) =>
                        h.name.toLowerCase() == name.toLowerCase() &&
                        h.id != habit?.id);

                    if (duplicate) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('This habit already exists!'),
                        ),
                      );
                      return;
                    }

                    setState(() {
                      if (habit == null) {
                        habits.add(Habit(
                          id: DateTime.now().microsecondsSinceEpoch.toString(),
                          name: name,
                          category: category,
                        ));
                      } else {
                        habit.name = name;
                        habit.category = category;
                      }
                    });

                    await saveHabits();
                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                  },
                  child: Text(habit == null ? 'Add' : 'Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> deleteHabit(Habit habit) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Habit?'),
        content: Text('Delete "${habit.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => habits.removeWhere((h) => h.id == habit.id));
      await saveHabits();
    }
  }

  Widget buildWeeklyProgress() {
    final now = DateTime.now();

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(7, (index) {
        final date = now.subtract(Duration(days: 6 - index));
        final key = dateKey(date);
        final count = habits.where((h) => h.completedDates.contains(key)).length;

        return Column(
          children: [
            Text(
              ['M', 'T', 'W', 'T', 'F', 'S', 'S'][date.weekday - 1],
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 8),
            CircleAvatar(
              radius: 17,
              backgroundColor: count > 0 ? green : cream,
              child: Text(
                '$count',
                style: TextStyle(
                  color: count > 0 ? Colors.white : Colors.black54,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F5EF),
        title: const Text(
          'Miriam\'s Habits',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: loadHabits,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: green,
        foregroundColor: Colors.white,
        onPressed: () => showHabitDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Habit'),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: green,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'YOUR DAILY JOURNEY',
                        style: TextStyle(
                          color: Colors.white70,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Small steps,\nBig changes!',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        '$completedCount of ${habits.length} habits completed',
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 10,
                          backgroundColor: Colors.white30,
                          color: const Color(0xFFE8C98B),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${(progress * 100).round()}% completed today',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Weekly Progress',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 15),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: buildWeeklyProgress(),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'My Habits',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${habits.length} habits',
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (habits.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(30),
                    child: Center(
                      child: Text('No habits yet. Tap Add Habit to begin!'),
                    ),
                  ),
                ...habits.map((habit) {
                  final completed = isCompleted(habit);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: completed,
                          activeColor: green,
                          onChanged: (_) => toggleHabit(habit),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                habit.name,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  decoration: completed
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${habit.category}  •  ${streak(habit)} day streak',
                                style: const TextStyle(
                                  color: Colors.black54,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit',
                          onPressed: () => showHabitDialog(habit: habit),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          onPressed: () => deleteHabit(habit),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 70),
              ],
            ),
    );
  }
}
