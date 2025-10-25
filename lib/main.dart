import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:image_picker/image_picker.dart';
import 'package:photo_view/photo_view.dart';
import 'package:hive/hive.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';

part 'main.g.dart';

// -------------------------------------------------------------------
// 1. DOMAIN LAYER (Models - Manual Parsing)
// -------------------------------------------------------------------

/// Model for extracted concepts
@HiveType(typeId: 0)
class ConceptModel {
  @HiveField(0)
  final String term;
  @HiveField(1)
  final String explanation;
  @HiveField(2)
  final String category;

  ConceptModel({
    required this.term,
    required this.explanation,
    required this.category,
  });

  // Manual FromJson Factory
  factory ConceptModel.fromJson(Map<String, dynamic> json) {
    return ConceptModel(
      term: json['term'] as String? ?? 'Unknown Term',
      explanation: json['explanation'] as String? ?? 'No explanation provided.',
      category: json['category'] as String? ?? 'General',
    );
  }
}

/// Model for overall AI results
@HiveType(typeId: 1)
class ConceptListModel {
  @HiveField(0)
  final List<ConceptModel> keyConcepts;

  ConceptListModel({required this.keyConcepts});

  // Manual FromJson Factory
  factory ConceptListModel.fromJson(Map<String, dynamic> json) {
    final List<dynamic>? conceptListJson = json['keyConcepts'];

    // Safety check: Ensure the list exists and is iterable
    final concepts = conceptListJson != null
        ? conceptListJson
            .map((i) => ConceptModel.fromJson(i as Map<String, dynamic>))
            .toList()
        : <ConceptModel>[]; // Return empty list if parsing fails

    return ConceptListModel(keyConcepts: concepts);
  }
}

// -------------------------------------------------------------------
// 2. DATA LAYER (Gemini Repository)
// -------------------------------------------------------------------

class GeminiRepository {
  // Load the API key from environment variables
  static final String apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';
  static final String apiModel = dotenv.env['GEMINI_API_MODEL'] ?? '';

  // JSON Schema that forces the AI to generate output in the specified format.
  static final outputSchema = Schema(
    SchemaType.object,
    properties: {
      'keyConcepts': Schema(
        SchemaType.array,
        items: Schema(
          SchemaType.object,
          properties: {
            'term': Schema(SchemaType.string,
                description: 'The important academic term found.'),
            'explanation': Schema(SchemaType.string,
                description:
                    'A short, college-freshman level explanation of the term in Thai.'),
            'category': Schema(SchemaType.string,
                description:
                    'The general subject category (e.g., Physics, History).'),
          },
          requiredProperties: ['term', 'explanation', 'category'],
        ),
      ),
    },
    requiredProperties: ['keyConcepts'],
  );

  // System Instruction: Role and rules for the AI
  static const String systemInstruction = '''
    You are an AI Academic Lens that analyzes images of documents or notes. 
    Your strict task is to identify the **5 most important academic terms** from the image and provide a concise explanation for each, suitable for a college freshman.
    You must return the output as a JSON object strictly following the provided schema. 
    The explanations must be in Thai.
    ''';

  final GenerativeModel _model;

  GeminiRepository()
      : _model = GenerativeModel(
            model: apiModel,
            apiKey: apiKey,
            systemInstruction: Content.text(systemInstruction)
  );

  Future<ConceptListModel> analyzeImage({required File imageFile}) async {
    if (apiKey.isEmpty) {
      throw Exception('Gemini API Key is missing. Please add your key to the code.');
    }

    final bytes = await imageFile.readAsBytes();
    final imagePart = DataPart('image/jpeg', bytes);

    final textPart = TextPart(
        'Identify the 5 most important academic concepts in this image and explain them.');

    final content = [Content.multi([imagePart, textPart])];

    // 2. Set Configuration for JSON Output
    final config = GenerationConfig(
      responseMimeType: 'application/json',
      responseSchema: outputSchema,
      temperature: 0.1,
    );

    // 3. Call API
    final response =
        await _model.generateContent(content, generationConfig: config);

    // 4. Decode JSON from AI (Manual Decoding)
    if (response.text == null || response.text!.isEmpty) {
      throw Exception('AI returned no content or an empty JSON string.');
    }

    try {
      // Clean up the output: Remove common JSON markdown wrappers (```json)
      final jsonString =
          response.text!.trim().replaceAll('```json\n', '').replaceAll('\n```', '');
      final jsonMap = jsonDecode(jsonString) as Map<String, dynamic>;

      // Use the manual fromJson factory
      return ConceptListModel.fromJson(jsonMap);
    } catch (e) {
      // Handle cases where the AI-generated JSON is problematic or parsing fails
      throw Exception('Failed to parse structured JSON from AI. Error: $e');
    }
  }
}

// -------------------------------------------------------------------
// 3. PRESENTATION LAYER (UI - HomeScreen)
// -------------------------------------------------------------------

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env");
  final appDocumentDir = await getApplicationDocumentsDirectory();
  Hive.init(appDocumentDir.path);
  Hive.registerAdapter(ConceptModelAdapter());
  Hive.registerAdapter(ConceptListModelAdapter());
  await Hive.openBox<ConceptListModel>('history');

  runApp(const AcademicLensApp());
}

class AcademicLensApp extends StatelessWidget {
  const AcademicLensApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Academic Lens V3.1',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.deepPurple, primary: const Color(0xFF673AB7)),
        useMaterial3: true,
        fontFamily: 'Inter',
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GeminiRepository _repository = GeminiRepository();
  final ImagePicker _picker = ImagePicker();

  List<ConceptModel> _localConcepts = [];
  File? _imageFile;
  bool _isLoading = false;
  String? _error;

  void _setLoading(bool loading, {String? error}) {
    setState(() {
      _isLoading = loading;
      _error = error;
    });
  }

  Future<void> _processImage(ImageSource source) async {
    if (GeminiRepository.apiKey.isEmpty) {
      _setLoading(false,
          error: '⚠️ Please add your Gemini API Key in the code first.');
      return;
    }

    final XFile? pickedFile = await _picker.pickImage(source: source);
    if (pickedFile == null) return;

    _setLoading(true);
    _localConcepts = []; // Clear previous results
    _imageFile = File(pickedFile.path);

    try {
      final result = await _repository.analyzeImage(imageFile: _imageFile!);
      final historyBox = Hive.box<ConceptListModel>('history');
      await historyBox.add(result);

      setState(() {
        _localConcepts = result.keyConcepts;
      });
    } catch (e) {
      // Display only the Error message without 'Exception:' prefix
      final errorMessage = e.toString().contains('Exception:')
          ? e.toString().replaceFirst('Exception: ', '')
          : e.toString();
      _setLoading(false, error: errorMessage);
      return;
    }
    _setLoading(false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Academic Lens',
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: Theme.of(context).colorScheme.primary,
        actions: [
          IconButton(
            icon: const Icon(Icons.history, color: Colors.white),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const HistoryScreen()),
              );
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildActionButtons(context),
                const SizedBox(height: 20),
                if (_error != null) _buildErrorCard(context),
                if (_imageFile != null) _buildImagePreview(),
                Expanded(
                  child: _buildConceptList(context),
                ),
              ],
            ),
          ),
          if (_isLoading) _buildLoadingOverlay(context),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _isLoading ? null : () => _processImage(ImageSource.camera),
            icon: const Icon(Icons.camera_alt),
            label: const Text('Take Photo', style: TextStyle(fontSize: 16)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _isLoading ? null : () => _processImage(ImageSource.gallery),
            icon: const Icon(Icons.photo_library),
            label: const Text('Pick Image', style: TextStyle(fontSize: 16)),
          ),
        ),
      ],
    );
  }

  Widget _buildImagePreview() {
    return Column(
      children: [
        const SizedBox(height: 10),
        GestureDetector(
          onTap: () {
            if (_imageFile != null) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      ZoomableImageScreen(imageFile: _imageFile!),
                ),
              );
            }
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              _imageFile!,
              height: 150,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Divider(),
      ],
    );
  }

  Widget _buildErrorCard(BuildContext context) {
    return Card(
      color: Colors.red.shade100,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Text(
          'Error: $_error',
          style: TextStyle(color: Colors.red.shade900, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildConceptList(BuildContext context) {
    if (!_isLoading && _localConcepts.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.school,
                size: 60,
                color: Theme.of(context).colorScheme.primary.withAlpha(128)),
            const SizedBox(height: 10),
            const Text('Scan documents to extract concepts.',
                style: TextStyle(fontSize: 18, color: Colors.grey)),
          ],
        ),
      );
    }

    if (_localConcepts.isEmpty) return const SizedBox.shrink();

    return ListView.builder(
      itemCount: _localConcepts.length,
      itemBuilder: (context, index) {
        final concept = _localConcepts[index];
        return Card(
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 12),
          child: ExpansionTile(
            backgroundColor: Colors.white,
            collapsedBackgroundColor: Colors.grey.shade50,
            leading: CircleAvatar(
              backgroundColor:
                  Theme.of(context).colorScheme.primary.withAlpha(26),
              child: Text('${index + 1}',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold)),
            ),
            title: Text(concept.term,
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            subtitle: Text('Category: ${concept.category}'),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  concept.explanation,
                  style: const TextStyle(fontSize: 14, height: 1.5),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLoadingOverlay(BuildContext context) {
    return Container(
      color: Colors.black54,
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 20),
              Text(
                'AI is reading and summarizing the concepts...',
                style: TextStyle(
                    fontSize: 16, color: Theme.of(context).colorScheme.primary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ZoomableImageScreen extends StatelessWidget {
  final File imageFile;

  const ZoomableImageScreen({super.key, required this.imageFile});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: PhotoView(
        imageProvider: FileImage(imageFile),
        minScale: PhotoViewComputedScale.contained,
        maxScale: PhotoViewComputedScale.covered * 2,
      ),
    );
  }
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<ConceptModel> _allConcepts = [];
  List<ConceptModel> _filteredConcepts = [];
  List<String> _categories = [];
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _loadConcepts();
    _searchController.addListener(_filterConcepts);
  }

  void _loadConcepts() {
    final historyBox = Hive.box<ConceptListModel>('history');
    _allConcepts =
        historyBox.values.expand((list) => list.keyConcepts).toList().reversed.toList();
    _categories = ['All', ..._allConcepts.map((c) => c.category).toSet().toList()..sort()];
    _filteredConcepts = _allConcepts;
  }

  void _filterConcepts() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredConcepts = _allConcepts.where((concept) {
        final matchesCategory = _selectedCategory == null || concept.category == _selectedCategory;

        final matchesQuery = query.isEmpty ||
            concept.term.toLowerCase().contains(query) ||
            concept.explanation.toLowerCase().contains(query) ||
            concept.category.toLowerCase().contains(query);

        return matchesCategory && matchesQuery;
      }).toList();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedCategory == null ? 'History (All)' : 'History (${_selectedCategory!})',
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: Theme.of(context).colorScheme.primary,
        actions: [
          PopupMenuButton<String>(
            onSelected: (String category) {
              setState(() {
                if (category == 'All') {
                  _selectedCategory = null;
                } else {
                  _selectedCategory = category;
                }
                _filterConcepts();
              });
            },
            itemBuilder: (BuildContext context) {
              return _categories.map((String category) {
                return PopupMenuItem<String>(
                  value: category,
                  child: Text(category),
                );
              }).toList();
            },
            child: Row(
              children: [
                const Icon(Icons.filter_list, color: Colors.white),
                Text(
                  _selectedCategory == null ? 'All' : _selectedCategory!,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Search',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12.0),
                ),
              ),
            ),
          ),
          Expanded(
            child: _filteredConcepts.isEmpty
                ? const Center(child: Text('No concepts found.'))
                : ListView.builder(
                    itemCount: _filteredConcepts.length,
                    itemBuilder: (context, index) {
                      final concept = _filteredConcepts[index];
                      return Card(
                        elevation: 2,
                        margin: const EdgeInsets.symmetric(
                            horizontal: 8.0, vertical: 4.0),
                        child: ExpansionTile(
                          backgroundColor: Colors.white,
                          collapsedBackgroundColor: Colors.grey.shade50,
                          title: Text(concept.term,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16)),
                          subtitle: Text('Category: ${concept.category}'),
                          children: <Widget>[
                            Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Text(
                                concept.explanation,
                                style:
                                    const TextStyle(fontSize: 14, height: 1.5),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
