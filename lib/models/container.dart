/// Stores Credential Information for a single account
class Container {
  /// Unique Identifier
  final int _id;

  /// Display label (e.g., "Google", "GitHub")
  final String _name;

  /// Username / handle for the account
  ///
  /// Stored encrypted in the database
  final String _username;

  /// Email address for the account
  ///
  /// Stored encrypted in the database
  final String _email;

  /// Phone number for the account
  ///
  /// Stored encrypted in the database
  final String _phone;

  /// Account password
  ///
  /// Stored encrypted in the database
  final String _password;

  /// Website URL or domain (e.g., "google.com")
  ///
  /// Stored as plaintext — used for autofill domain matching
  final String _url;

  /// Free-form notes (recovery codes, security questions, etc.)
  ///
  /// Stored encrypted in the database
  final String _notes;

  /// Favicon URL for visual identification
  ///
  /// Derived from [_url] — stored as plaintext
  final String _faviconUrl;

  /// Websites or Android package names where this account is used for login
  /// (e.g., OAuth / "Sign in with Google"). Stored as plaintext JSON list.
  final List<String> _linkedSites;

  /// Creates a [Container] with all credential fields
  ///
  /// New fields ([username], [email], [phone], [url], [notes], [faviconUrl],
  /// [linkedSites]) default to empty values for backward compatibility.
  Container({
    required int id,
    required String name,
    String username = '',
    String email = '',
    String phone = '',
    required String password,
    String url = '',
    String notes = '',
    String faviconUrl = '',
    List<String> linkedSites = const [],
  })  : _id = id,
        _name = name,
        _username = username,
        _email = email,
        _phone = phone,
        _password = password,
        _url = url,
        _notes = notes,
        _faviconUrl = faviconUrl,
        _linkedSites = List.unmodifiable(linkedSites);

  /// Unique Identifier for Container
  int get id => _id;

  /// Container | Account Name
  String get name => _name;

  /// Username / handle for [name]
  String get username => _username;

  /// Email address for [name]
  String get email => _email;

  /// Phone number for [name]
  String get phone => _phone;

  /// Password of [name]
  String get password => _password;

  /// Website URL or domain associated with [name]
  String get url => _url;

  /// Free-form notes for [name]
  String get notes => _notes;

  /// Favicon URL for visual identification of [name]
  String get faviconUrl => _faviconUrl;

  /// Linked websites or package names where this account is used to log in
  List<String> get linkedSites => _linkedSites;

  /// JSON representation of Container
  ///
  /// Excludes [id] — used for backup export
  Map<String, dynamic> toJson() => {
        'name': _name,
        'username': _username,
        'email': _email,
        'phone': _phone,
        'password': _password,
        'url': _url,
        'notes': _notes,
        'favicon_url': _faviconUrl,
        'linked_sites': _linkedSites,
      };
}
