import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/material.dart';

class GenerativeBusinessChatScreen extends StatefulWidget {
  const GenerativeBusinessChatScreen({super.key, required this.hindi});
  final bool hindi;

  @override
  State<GenerativeBusinessChatScreen> createState() => _GenerativeBusinessChatScreenState();
}

class _GenerativeBusinessChatScreenState extends State<GenerativeBusinessChatScreen> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<_BusinessChatMessage> _messages = [];
  late ChatSession _chat;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final model = FirebaseAI.googleAI().generativeModel(
      model: 'gemini-3.8-flash',
    );
    _chat = model.startChat();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final question = _input.text.trim();
    if (question.isEmpty || _sending) return;
    _input.clear();
    setState(() {
      _messages.add(_BusinessChatMessage(text: question, fromUser: true));
      _sending = true;
    });
    _scrollToBottom();
    try {
      final prompt = '''
You are the Generative AI business assistant inside Bharat Business Saathi.
Reply in clear, simple Hindi unless the user writes in English.
Help with small-business ideas, customer service, marketing, stock planning,
basic business calculations, productivity and general business questions.
Do not claim to have read the user's saved app records. No business records or
customer personal data are being provided to you. Never invent figures,
transactions, GST rules or legal requirements. For accounting, tax or legal
matters, explain that your answer is general information and recommend checking
with a qualified adult/professional. Be practical, concise and respectful.

User question: $question
''';
      final response = await _chat.sendMessage(Content.text(prompt));
      final answer = response.text?.trim();
      if (!mounted) return;
      setState(() {
        _messages.add(_BusinessChatMessage(
          text: (answer == null || answer.isEmpty)
              ? (widget.hindi ? 'अभी जवाब नहीं मिला। दोबारा पूछें।' : 'No response received. Please try again.')
              : answer,
          fromUser: false,
        ));
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add(_BusinessChatMessage(
          text: widget.hindi
              ? 'AI से कनेक्शन नहीं हो पाया। इंटरनेट, Firebase AI Logic और App Check सेटअप जाँचें। फिर कोशिश करें।'
              : 'Could not connect to AI. Check internet, Firebase AI Logic and App Check setup, then try again.',
          fromUser: false,
        ));
      });
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hindi;
    return Scaffold(
      appBar: AppBar(
        title: Text(hi ? 'Generative AI बिजनेस चैट' : 'Generative AI Business Chat'),
        actions: [
          IconButton(
            tooltip: hi ? 'चैट साफ करें' : 'Clear chat',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: _sending
                ? null
                : () => setState(() {
                      _messages.clear();
                      final model = FirebaseAI.googleAI().generativeModel(
                        model: 'gemini-3.8-flash',
                      );
                      _chatReset(model);
                    }),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF263D92), Color(0xFF7446C8)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.auto_awesome, color: Colors.white, size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    hi
                        ? 'Gemini AI से बिजनेस के सवाल पूछें। यह चैट आपके रिकॉर्ड अपने-आप नहीं पढ़ती।'
                        : 'Ask Gemini AI business questions. This chat does not automatically read your records.',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.forum_rounded, size: 48, color: Color(0xFF7451C8)),
                          const SizedBox(height: 12),
                          Text(
                            hi ? 'नमस्ते! अपने बिजनेस के बारे में कुछ भी पूछें।' : 'Hello! Ask anything about your business.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            hi ? 'उदाहरण: कम बजट में ग्राहकों तक कैसे पहुँचें?' : 'Example: How can I reach customers on a small budget?',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                    itemCount: _messages.length + (_sending ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) {
                        return const Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2.5),
                            ),
                          ),
                        );
                      }
                      final message = _messages[index];
                      return Align(
                        alignment: message.fromUser ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * .82,
                          ),
                          margin: const EdgeInsets.symmetric(vertical: 5),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          decoration: BoxDecoration(
                            color: message.fromUser ? const Color(0xFF3157C8) : Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: message.fromUser ? null : Border.all(color: Theme.of(context).dividerColor),
                          ),
                          child: SelectableText(
                            message.text,
                            style: TextStyle(
                              color: message.fromUser ? Colors.white : Theme.of(context).colorScheme.onSurface,
                              height: 1.35,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        hintText: hi ? 'अपना सवाल लिखें…' : 'Type your question…',
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF3157C8),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(50, 50),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Text(
              hi
                  ? 'AI के जवाबों में गलती हो सकती है। जरूरी फैसलों से पहले जाँच करें।'
                  : 'AI can make mistakes. Verify important decisions.',
              style: const TextStyle(fontSize: 10, color: Colors.grey),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  void _chatReset(GenerativeModel model) {
    _chat = model.startChat();
  }
}

class _BusinessChatMessage {
  const _BusinessChatMessage({required this.text, required this.fromUser});
  final String text;
  final bool fromUser;
}
