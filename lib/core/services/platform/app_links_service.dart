import 'package:app_links/app_links.dart';

abstract class AppLinksService {
  Stream<Uri> get uriLinkStream;

  Future<Uri?> getInitialLink();
}

class DefaultAppLinksService implements AppLinksService {
  DefaultAppLinksService({AppLinks? appLinks})
    : _appLinks = appLinks ?? AppLinks();

  final AppLinks _appLinks;

  @override
  Stream<Uri> get uriLinkStream => _appLinks.uriLinkStream;

  @override
  Future<Uri?> getInitialLink() => _appLinks.getInitialLink();
}
