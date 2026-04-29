import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

void main() async {
  await Hive.initFlutter();
  await Hive.openBox('offline_scans');
  runApp(MaterialApp(debugShowCheckedModeBanner: false, home: JobSelectionScreen()));
}

class JobSelectionScreen extends StatefulWidget {
  @override
  _JobSelectionScreenState createState() => _JobSelectionScreenState();
}

class _JobSelectionScreenState extends State<JobSelectionScreen> {
  List jobs = [];
  // Aapka Updated URL
  final String apiUrl = "https://script.google.com/macros/s/AKfycbxlA6OR2dpnFv9jb8voWlcJuaBxP6AjOHL1iMC4Fo0iILmlmS6IwGnIg8BWLUTlFks/exec";

  fetchJobs() async {
    try {
      var res = await http.get(Uri.parse("$apiUrl?action=getJobs"));
      setState(() { jobs = jsonDecode(res.body); });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Connection Error! Check Internet")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Select Job"), backgroundColor: Colors.blue[800], actions: [IconButton(icon: Icon(Icons.refresh), onPressed: fetchJobs)]),
      body: jobs.isEmpty 
        ? Center(child: Text("Press Refresh to Load Jobs"))
        : ListView.builder(
            itemCount: jobs.length,
            itemBuilder: (context, i) {
              return Card(
                margin: EdgeInsets.all(8),
                child: ListTile(
                  title: Text("JOB: ${jobs[i]['jobNo']}", style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text("Color: ${jobs[i]['color']} | Bundles: ${jobs[i]['totalBundles']}"),
                  trailing: Icon(Icons.arrow_forward_ios),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (c) => ScannerScreen(job: jobs[i], apiUrl: apiUrl))),
                ),
              );
            },
          ),
    );
  }
}

class ScannerScreen extends StatefulWidget {
  final dynamic job;
  final String apiUrl;
  ScannerScreen({this.job, this.apiUrl});

  @override
  _ScannerScreenState createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  Box scanBox = Hive.box('offline_scans');

  void onScan(String code) {
    if (code.contains(widget.job['jobNo'])) {
      if (scanBox.containsKey(code)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("DUPLICATE SCAN!"), backgroundColor: Colors.red));
      } else {
        scanBox.put(code, {
          'barcode': code,
          'jobNo': widget.job['jobNo'],
          'timestamp': DateTime.now().toString(),
          'bundleNo': code.split(widget.job['jobNo'])[0],
          'pcs': widget.job['pcsPerBundle']
        });
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Bundle Scanned OK"), backgroundColor: Colors.green));
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("WRONG JOB BUNDLE!"), backgroundColor: Colors.orange));
    }
  }

  syncData() async {
    var scans = scanBox.values.where((s) => s['jobNo'] == widget.job['jobNo']).toList();
    if (scans.isEmpty) return;
    
    var response = await http.post(Uri.parse(widget.apiUrl), body: jsonEncode({"action": "uploadScans", "scans": scans}));
    if (response.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Successfully Synced to Google Sheet!")));
    }
  }

  @override
  Widget build(BuildContext context) {
    int currentScans = scanBox.values.where((s) => s['jobNo'] == widget.job['jobNo']).length;
    return Scaffold(
      appBar: AppBar(title: Text("${widget.job['jobNo']} ($currentScans/${widget.job['totalBundles']})")),
      body: Column(
        children: [
          Expanded(child: MobileScanner(onDetect: (barcode, args) {
            if (barcode.rawValue != null) onScan(barcode.rawValue!);
          })),
          Container(
            padding: EdgeInsets.all(20),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(minimumSize: Size(double.infinity, 60), backgroundColor: Colors.green[700]),
              onPressed: syncData, 
              child: Text("SYNC TO EXCEL", style: TextStyle(color: Colors.white, fontSize: 18))
            ),
          )
        ],
      ),
    );
  }
}
