import 'package:flutter/material.dart';

import '../services/scanner_session_service.dart';

/// Owns scanner leases through the route's reverse transition and disposal.
class ScannerSessionRoute<T> extends MaterialPageRoute<T> {
  ScannerSessionRoute({required super.builder, required this.leaseOwner});

  final ScannerSessionLeaseOwner leaseOwner;

  @override
  void dispose() {
    leaseOwner.dispose();
    super.dispose();
  }
}
