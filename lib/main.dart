import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'platform_detect.dart'
if (dart.library.html) 'platform_detect_web.dart';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Attendance App',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: HomeScreen(),
    );
  }
}

class HomeScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Attendance App'),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => TimeTableScreen()),
                );
              },
              child: Text('Time Table'),
              style: ElevatedButton.styleFrom(
                minimumSize: Size(200, 60),
                textStyle: TextStyle(fontSize: 18),
              ),
            ),
            SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ClassListScreen()),
                );
              },
              child: Text('Classes'),
              style: ElevatedButton.styleFrom(
                minimumSize: Size(200, 60),
                textStyle: TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TimeTableScreen extends StatefulWidget {
  @override
  _TimeTableScreenState createState() => _TimeTableScreenState();
}

class _TimeTableScreenState extends State<TimeTableScreen> {
  List<List<String>> timeTable = [];
  bool hasTimeTable = false;

  @override
  void initState() {
    super.initState();
    _loadTimeTable();
  }

  Future<void> _loadTimeTable() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? timeTableJson = prefs.getString('time_table');

    if (timeTableJson != null) {
      List<dynamic> decoded = json.decode(timeTableJson);
      setState(() {
        timeTable = decoded.map((row) => List<String>.from(row)).toList();
        hasTimeTable = timeTable.isNotEmpty && timeTable[0].isNotEmpty;
      });
    }
  }

  Future<void> _importTimeTable() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );

      if (result != null && result.files.isNotEmpty) {
        Uint8List? bytes = result.files.first.bytes;

        if (bytes == null && result.files.first.path != null) {
          final file = File(result.files.first.path!);
          bytes = await file.readAsBytes();
        }

        if (bytes != null) {
          var excel = Excel.decodeBytes(bytes);
          List<List<String>> newTimeTable = [];

          for (var sheet in excel.tables.keys) {
            var rows = excel.tables[sheet]?.rows;
            if (rows == null) continue;

            for (var row in rows) {
              List<String> tableRow = [];
              for (var cell in row) {
                tableRow.add(cell?.value?.toString() ?? '');
              }
              newTimeTable.add(tableRow);
            }
            break;
          }

          SharedPreferences prefs = await SharedPreferences.getInstance();
          await prefs.setString('time_table', json.encode(newTimeTable));

          setState(() {
            timeTable = newTimeTable;
            hasTimeTable = true;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Time table imported successfully')),
          );
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error importing time table: $e')),
      );
    }
  }

  Future<void> _deleteTimeTable() async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Time Table'),
        content: Text('Are you sure you want to delete the time table?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete'),
          ),
        ],
      ),
    ) ?? false;

    if (confirm) {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove('time_table');
      setState(() {
        timeTable = [];
        hasTimeTable = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Time table deleted')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Time Table'),
        actions: [
          if (hasTimeTable)
            IconButton(
              icon: Icon(Icons.delete),
              onPressed: _deleteTimeTable,
            ),
          IconButton(
            icon: Icon(Icons.upload_file),
            onPressed: _importTimeTable,
          ),
        ],
      ),
      body: hasTimeTable
          ? SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SingleChildScrollView(
          child: DataTable(
            columns: timeTable.isNotEmpty
                ? timeTable[0].map((header) => DataColumn(label: Text(header))).toList()
                : [],
            rows: timeTable.length > 1
                ? timeTable.sublist(1).map((row) => DataRow(
              cells: row.map((cell) => DataCell(Text(cell))).toList(),
            )).toList()
                : [],
          ),
        ),
      )
          : Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'No time table available',
              style: TextStyle(fontSize: 18, color: Colors.grey),
            ),
            SizedBox(height: 20),
            ElevatedButton(
              onPressed: _importTimeTable,
              child: Text('Import Time Table from Excel'),
            ),
          ],
        ),
      ),
    );
  }
}

class ClassListScreen extends StatefulWidget {
  @override
  _ClassListScreenState createState() => _ClassListScreenState();
}

class _ClassListScreenState extends State<ClassListScreen> {
  List<String> classes = [];

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  Future<void> _loadClasses() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      classes = prefs.getStringList('classes') ?? [];
    });
  }

  Future<void> _addClass() async {
    TextEditingController controller = TextEditingController();

    String? className = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Enter Class Name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: 'Class Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text('OK'),
          ),
        ],
      ),
    );

    if (className != null && className.trim().isNotEmpty) {
      classes.add(className.trim());
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('classes', classes);
      setState(() {});
    }
  }

  Future<void> _deleteClass(String className) async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Class'),
        content: Text('Are you sure you want to delete "$className"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete'),
          ),
        ],
      ),
    ) ?? false;

    if (confirm) {
      classes.remove(className);
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('classes', classes);
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Classes'),
      ),
      body: classes.isEmpty
          ? Center(
        child: Text(
          'No classes yet.\nTap the + button to add a class.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, color: Colors.grey),
        ),
      )
          : ListView.builder(
        itemCount: classes.length,
        itemBuilder: (context, index) {
          String className = classes[index];
          return ListTile(
            title: Text(className),
            trailing: IconButton(
              icon: Icon(Icons.delete),
              onPressed: () => _deleteClass(className),
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => StudentListScreen(className: className),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addClass,
        child: Icon(Icons.add),
      ),
    );
  }
}

class StudentListScreen extends StatefulWidget {
  final String className;
  StudentListScreen({required this.className});

  @override
  _StudentListScreenState createState() => _StudentListScreenState();
}

class _StudentListScreenState extends State<StudentListScreen> {
  List<String> students = [];

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  Future<void> _loadStudents() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      students = prefs.getStringList('students_${widget.className}') ?? [];
    });
  }

  Future<void> _importExcel() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );

      if (result != null && result.files.isNotEmpty) {
        Uint8List? bytes = result.files.first.bytes;

        if (bytes == null && result.files.first.path != null) {
          final file = File(result.files.first.path!);
          bytes = await file.readAsBytes();
        }

        if (bytes != null) {
          var excel = Excel.decodeBytes(bytes);

          List<String> importedStudents = [];

          for (var sheet in excel.tables.keys) {
            var rows = excel.tables[sheet]?.rows;
            if (rows == null) continue;

            for (int i = 1; i < rows.length; i++) {
              var row = rows[i];
              if (row.length > 1 && row[1] != null && row[1]!.value != null) {
                importedStudents.add(row[1]!.value.toString().trim());
              }
            }
            break;
          }

          if (importedStudents.isNotEmpty) {
            SharedPreferences prefs = await SharedPreferences.getInstance();
            await prefs.setStringList('students_${widget.className}', importedStudents);
            setState(() {
              students = importedStudents;
            });

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Imported ${importedStudents.length} students')),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('No valid student data found in Excel')),
            );
          }
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error importing Excel: $e')),
      );
    }
  }

  Future<void> _addStudent() async {
    TextEditingController controller = TextEditingController();

    String? studentName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Enter Student Name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(hintText: 'Student Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text('OK'),
          ),
        ],
      ),
    );

    if (studentName != null && studentName.trim().isNotEmpty) {
      students.add(studentName.trim());
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('students_${widget.className}', students);
      setState(() {});
    }
  }

  Future<void> _deleteStudent(String studentName) async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete Student'),
        content: Text('Are you sure you want to delete "$studentName"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Delete'),
          ),
        ],
      ),
    ) ?? false;

    if (confirm) {
      students.remove(studentName);
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('students_${widget.className}', students);
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Students of ${widget.className}'),
      ),
      body: students.isEmpty
          ? Center(
        child: Text(
          'No students yet.\nUse the buttons below to add students.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, color: Colors.grey),
        ),
      )
          : ListView.builder(
        itemCount: students.length,
        itemBuilder: (context, index) {
          String student = students[index];
          return ListTile(
            title: Text(student),
            trailing: IconButton(
              icon: Icon(Icons.delete),
              onPressed: () => _deleteStudent(student),
            ),
          );
        },
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton(
            heroTag: 'import_${widget.className}',
            onPressed: _importExcel,
            child: Icon(Icons.file_upload),
            mini: true,
          ),
          SizedBox(height: 10),
          FloatingActionButton(
            heroTag: 'add_${widget.className}',
            onPressed: _addStudent,
            child: Icon(Icons.add),
            mini: true,
          ),
          SizedBox(height: 10),
          FloatingActionButton(
            heroTag: 'attendance_${widget.className}',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AttendanceScreen(className: widget.className),
                ),
              );
            },
            child: Icon(Icons.check_box),
            mini: true,
          ),
          SizedBox(height: 10),
          FloatingActionButton(
            heroTag: 'preview_${widget.className}',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PreviewScreen(
                    className: widget.className,
                    students: students,
                  ),
                ),
              );
            },
            child: Icon(Icons.preview),
            mini: true,
          ),
          SizedBox(height: 10),
          FloatingActionButton(
            heroTag: 'export_${widget.className}',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ExportScreen(
                    className: widget.className,
                    students: students,
                  ),
                ),
              );
            },
            child: Icon(Icons.download),
            mini: true,
          ),
        ],
      ),
    );
  }
}

class AttendanceScreen extends StatefulWidget {
  final String className;
  AttendanceScreen({required this.className});

  @override
  _AttendanceScreenState createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  DateTime selectedDate = DateTime.now();
  Map<String, List<bool?>> attendance = {}; // Map of student -> list of hours (0-6)
  List<String> students = [];
  int selectedHour = 0;

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  Future<void> _loadStudents() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    setState(() {
      students = prefs.getStringList('students_${widget.className}') ?? [];
    });

    final String dateKey = DateFormat('yyyy-MM-dd').format(selectedDate);
    for (var st in students) {
      String key = 'attendance_${widget.className}_${dateKey}_$st';
      String? attendanceData = prefs.getString(key);

      if (attendanceData != null) {
        List<bool> hours = attendanceData.split(',').map((e) => e == '1').toList();
        attendance[st] = hours.cast<bool?>();
      } else {
        attendance[st] = List.filled(7, null); // Null means not marked
      }
    }

    setState(() {});
  }

  Future<void> _saveAttendance() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final String dateKey = DateFormat('yyyy-MM-dd').format(selectedDate);

    // Update the attendance for the specific hour
    for (var student in students) {
      bool? isPresent = attendance[student]![selectedHour];
      String key = 'attendance_${widget.className}_${dateKey}_${student}_${selectedHour}';

      if (isPresent != null) {
        await prefs.setString(key, isPresent ? '1' : '0');
      } else {
        await prefs.remove(key); // Remove if unmarked
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Attendance saved for Hour ${selectedHour + 1}')),
    );
  }

  Future<void> _pickDate() async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      setState(() {
        selectedDate = picked;
      });
      _loadStudents();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Attendance - ${widget.className}'),
        actions: [
          IconButton(onPressed: _pickDate, icon: Icon(Icons.date_range)),
          IconButton(onPressed: _saveAttendance, icon: Icon(Icons.save)),
        ],
      ),
      body: students.isEmpty
          ? Center(
        child: Text(
          'No students to mark attendance for.',
          style: TextStyle(fontSize: 18, color: Colors.grey),
        ),
      )
          : Column(
        children: [
          Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Date: ${DateFormat('yyyy-MM-dd').format(selectedDate)}',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: DropdownButtonFormField<int>(
              value: selectedHour,
              items: List.generate(7, (index) => DropdownMenuItem(
                value: index,
                child: Text('Hour ${index + 1}'),
              )),
              onChanged: (value) {
                setState(() {
                  selectedHour = value!;
                });
              },
              decoration: InputDecoration(
                labelText: 'Select Hour',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: students.length,
              itemBuilder: (context, index) {
                String student = students[index];
                bool isPresent = attendance[student]?[selectedHour] ?? true;

                return CheckboxListTile(
                  title: Text(student),
                  value: isPresent,
                  onChanged: (val) {
                    setState(() {
                      if (attendance[student] != null) {
                        attendance[student]![selectedHour] = val ?? true;
                      }
                    });
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class PreviewScreen extends StatefulWidget {
  final String className;
  final List<String> students;
  PreviewScreen({required this.className, required this.students});

  @override
  _PreviewScreenState createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  DateTime fromDate = DateTime.now();
  DateTime toDate = DateTime.now();
  Map<String, Map<int, List<String>>> attendancePreview = {};

  Future<void> _pickFromDate() async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: fromDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      setState(() {
        fromDate = picked;
      });
    }
  }

  Future<void> _pickToDate() async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: toDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      setState(() {
        toDate = picked;
      });
    }
  }

  Future<void> _loadPreview() async {
    if (fromDate.isAfter(toDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('From date must be before To date')),
      );
      return;
    }

    SharedPreferences prefs = await SharedPreferences.getInstance();
    Map<String, Map<int, List<String>>> tempAttendance = {};
    DateTime current = fromDate;

    while (!current.isAfter(toDate)) {
      final String dateKey = DateFormat('yyyy-MM-dd').format(current);
      Map<int, List<String>> dateData = {};

      for (int hour = 0; hour < 7; hour++) {
        List<String> absentees = [];
        bool hasSavedDataForThisHour = false;

        for (var student in widget.students) {
          String? status = prefs.getString('attendance_${widget.className}_${dateKey}_${student}_${hour}');
          if (status != null) {
            hasSavedDataForThisHour = true;
            if (status == '0') {
              absentees.add(student);
            }
          }
        }

        if (hasSavedDataForThisHour) {
          dateData[hour] = absentees;
        }
      }

      if (dateData.isNotEmpty) {
        tempAttendance[dateKey] = dateData;
      }
      current = current.add(Duration(days: 1));
    }

    setState(() {
      attendancePreview = tempAttendance;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Preview - ${widget.className}'),
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    Text('From Date'),
                    TextButton(
                      onPressed: _pickFromDate,
                      child: Text(DateFormat('yyyy-MM-dd').format(fromDate)),
                    ),
                  ],
                ),
                Column(
                  children: [
                    Text('To Date'),
                    TextButton(
                      onPressed: _pickToDate,
                      child: Text(DateFormat('yyyy-MM-dd').format(toDate)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: _loadPreview,
            child: Text('Load Preview'),
          ),
          Expanded(
            child: attendancePreview.isEmpty
                ? Center(
              child: Text(
                'No attendance data to display.\nSelect a date range and tap "Load Preview".',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
            )
                : ListView(
              children: attendancePreview.entries.map((dateEntry) {
                String date = dateEntry.key;
                Map<int, List<String>> hoursData = dateEntry.value;

                List<Widget> hourTiles = hoursData.entries.map((hourEntry) {
                  int hour = hourEntry.key;
                  List<String> absentees = hourEntry.value;

                  return ExpansionTile(
                    title: Text('Hour ${hour + 1}', style: TextStyle(fontWeight: FontWeight.bold)),
                    children: absentees.isNotEmpty
                        ? absentees.map((student) {
                      return ListTile(
                        title: Text(student),
                      );
                    }).toList()
                        : [
                      ListTile(
                        title: Text('All students were present.'),
                      ),
                    ],
                  );
                }).toList();

                return Card(
                  margin: EdgeInsets.all(8),
                  child: ExpansionTile(
                    title: Text(date, style: TextStyle(fontWeight: FontWeight.bold)),
                    children: hourTiles,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class ExportScreen extends StatefulWidget {
  final String className;
  final List<String> students;
  ExportScreen({required this.className, required this.students});

  @override
  _ExportScreenState createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  DateTime fromDate = DateTime.now();
  DateTime toDate = DateTime.now();

  Future<void> _pickFromDate() async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: fromDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      setState(() {
        fromDate = picked;
      });
    }
  }

  Future<void> _pickToDate() async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: toDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      setState(() {
        toDate = picked;
      });
    }
  }

  Future<void> _exportToExcel() async {
    if (fromDate.isAfter(toDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('From date must be before To date')),
      );
      return;
    }

    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();

      var excel = Excel.createExcel();
      var sheet = excel['Attendance'];

      // Create headers
      sheet.cell(CellIndex.indexByString('A1')).value = 'Student Name';
      DateTime current = fromDate;
      int column = 1;

      while (!current.isAfter(toDate)) {
        String dateHeader = DateFormat('yyyy-MM-dd').format(current);
        sheet.cell(CellIndex.indexByString('${String.fromCharCode(65 + column)}1')).value = dateHeader;
        current = current.add(Duration(days: 1));
        column++;
      }

      // Add student data
      for (int i = 0; i < widget.students.length; i++) {
        String student = widget.students[i];
        sheet.cell(CellIndex.indexByString('A${i + 2}')).value = student;

        current = fromDate;
        column = 1;

        while (!current.isAfter(toDate)) {
          String dateKey = DateFormat('yyyy-MM-dd').format(current);
          String status = 'Present';

          // Check if there is at least one "Absent" status for this student on this day
          bool hasAbsent = false;
          for (int hour = 0; hour < 7; hour++) {
            String? attendanceData = prefs.getString('attendance_${widget.className}_${dateKey}_${student}_${hour}');
            if (attendanceData == '0') {
              hasAbsent = true;
              break;
            }
          }
          if (hasAbsent) {
            status = 'Absent';
          }

          sheet.cell(CellIndex.indexByString('${String.fromCharCode(65 + column)}${i + 2}')).value = status;
          current = current.add(Duration(days: 1));
          column++;
        }
      }

      final excelData = excel.encode();

      if (excelData != null) {
        final fileName = '${widget.className}_attendance_${DateFormat('yyyyMMdd').format(fromDate)}_to_${DateFormat('yyyyMMdd').format(toDate)}.xlsx';

        PlatformHelper.downloadFile(fileName, excelData);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Attendance exported successfully')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: Failed to encode Excel file')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error exporting: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Export - ${widget.className}'),
      ),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    Text('From Date'),
                    TextButton(
                      onPressed: _pickFromDate,
                      child: Text(DateFormat('yyyy-MM-dd').format(fromDate)),
                    ),
                  ],
                ),
                Column(
                  children: [
                    Text('To Date'),
                    TextButton(
                      onPressed: _pickToDate,
                      child: Text(DateFormat('yyyy-MM-dd').format(toDate)),
                    ),
                  ],
                ),
              ],
            ),
            SizedBox(height: 20),
            ElevatedButton(
              onPressed: _exportToExcel,
              child: Text('Export to Excel'),
              style: ElevatedButton.styleFrom(
                minimumSize: Size(200, 50),
              ),
            ),
          ],
        ),
      ),
    );
  }
}