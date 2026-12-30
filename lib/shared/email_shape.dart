/// Whether [text] looks like an email address: something, an @, and a name
/// with a dot in it. The same rule as the backend and the other forms.
///
/// Deliberately loose. A code sent to the address is what proves it, and a
/// stricter pattern turned away real ones: names ending in more than four
/// letters (`.africa`, `.online`) and addresses with a `+`.
bool looksLikeEmail(String text) => _shape.hasMatch(text.trim());

final _shape = RegExp(r'^[^\s@]+@[^\s@.]+(\.[^\s@.]+)*\.[^\s@.]{2,}$');
