// Repository: the only place the Plans & billing centre talks to the ApiClient
// (so widget tests can give the page a fake).
import 'dart:typed_data';

import '../../../shared/api_client.dart';

class PartnerCentreRepository {
  PartnerCentreRepository(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> overview() => _api.partnerCentre();
  Future<Map<String, dynamic>> entitlements() =>
      _api.partnerCentreEntitlements();
  Future<Map<String, dynamic>> plans() => _api.partnerCentrePlans();
  Future<Map<String, dynamic>> preview(Map<String, dynamic> body) =>
      _api.partnerCentrePreview(body);
  Future<Map<String, dynamic>> act(String action, Map<String, dynamic> body) =>
      _api.partnerCentreAct(action, body);
  Future<Map<String, dynamic>> notifications() =>
      _api.partnerCentreNotifications();
  Future<Map<String, dynamic>> terms() => _api.partnerCentreTerms();
  Future<Map<String, dynamic>> billingSetup() => _api.partnerBillingSetup();
  Future<Map<String, dynamic>> submitBillingSetup(Map<String, dynamic> body) =>
      _api.submitPartnerBillingSetup(body);
  Future<Map<String, dynamic>> enquiries() => _api.partnerEnquiries();
  Future<Map<String, dynamic>> enquiry(String id) => _api.partnerEnquiry(id);
  Future<Map<String, dynamic>> openEnquiry(Map<String, dynamic> body) =>
      _api.openPartnerEnquiry(body);
  Future<Map<String, dynamic>> replyEnquiry(String id, String message) =>
      _api.replyPartnerEnquiry(id, message);
  Future<Map<String, dynamic>> invoices() => _api.partnerOwnInvoices();
  Future<Map<String, dynamic>> paymentMethods() => _api.partnerPaymentMethods();
  Future<Map<String, dynamic>> invoice(String id) => _api.partnerOwnInvoice(id);
  Future<Uint8List> invoicePdf(String id) => _api.partnerInvoicePdf(id);
  Future<Map<String, dynamic>> receipt(String attemptId) =>
      _api.partnerPaymentReceipt(attemptId);
  Future<Map<String, dynamic>> payments() => _api.partnerPayments();
  Future<Map<String, dynamic>> paymentNotice(
    String invoiceId,
    Map<String, dynamic> body,
  ) => _api.partnerPaymentNotice(invoiceId, body);
  Future<Map<String, dynamic>> checkout(
    String invoiceId, {
    required String phone,
    String? operator,
    required String idempotencyKey,
  }) => _api.partnerCheckout(
    invoiceId,
    phone: phone,
    operator: operator,
    idempotencyKey: idempotencyKey,
  );
  Future<Map<String, dynamic>> attempt(String id) =>
      _api.partnerPaymentAttempt(id);
  Future<Map<String, dynamic>> addOnsMine() => _api.partnerAddOnsMine();
  Future<Map<String, dynamic>> addOnOffers() => _api.partnerAddOnOffers();
  Future<Map<String, dynamic>> addOnPreview(List<Map<String, dynamic>> items) =>
      _api.partnerAddOnPreview(items);
  Future<Map<String, dynamic>> addOnOrder(Map<String, dynamic> body) =>
      _api.partnerAddOnOrder(body);
  Future<Map<String, dynamic>> addOnCancel(String id, String reason) =>
      _api.partnerAddOnCancel(id, reason);
  Future<Map<String, dynamic>> addOnResume(String id) =>
      _api.partnerAddOnResume(id);
  Future<Map<String, dynamic>> usage() => _api.partnerUsage();
}
