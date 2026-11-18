import 'dart:async';

import 'package:strivara/core/services/platform/app_links_service.dart';

class FakeAppLinksService implements AppLinksService {
  FakeAppLinksService({this.initialLink});

  final Uri? initialLink;
  final _controller = StreamController<Uri>.broadcast();

  @override
  Stream<Uri> get uriLinkStream => _controller.stream;

  @override
  Future<Uri?> getInitialLink() async => initialLink;

  void add(Uri uri) {
    _controller.add(uri);
  }

  void addError(Object error) {
    _controller.addError(error);
  }

  Future<void> close() {
    return _controller.close();
  }
}

class EmptyAppLinksService implements AppLinksService {
  const EmptyAppLinksService();

  @override
  Stream<Uri> get uriLinkStream => const Stream<Uri>.empty();

  @override
  Future<Uri?> getInitialLink() async => null;
}
