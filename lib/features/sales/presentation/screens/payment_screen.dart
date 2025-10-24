import 'package:flutter/material.dart';
import '../../../../core/domain/entities/sale.dart';
import '../../../../di.dart';
import '../../../sales/domain/use_cases/create_sale.dart';
import 'package:flutter/services.dart';
import '../../../product_management/domain/use_cases/get_products.dart';
import 'package:qr_flutter/qr_flutter.dart';

class PaymentScreen extends StatefulWidget {
  final List<SaleItem> items;
  final String? userId;
  final String? branchId;
  final String? warehouseId;
  const PaymentScreen({required this.items, this.userId, this.branchId, this.warehouseId, super.key});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String _method = 'efectivo';
  bool _working = false;
  final Map<String, String> _productNameMap = {};


  Future<void> _loadProductNames() async {
    try {
      final res = await sl.get<GetProducts>().call();
      res.fold((f) => null, (ps) {
        for (final p in ps) {
          try {
            final id = p is Map ? (p['id']?.toString() ?? '') : ((p.id as String?) ?? '');
            final name = p is Map ? (p['name']?.toString() ?? '') : ((p.name as String?) ?? '');
            if (id.isNotEmpty && name.isNotEmpty) _productNameMap[id] = name;
          } catch (_) {}
        }
      });
      if (mounted) setState(() {});
    } catch (_) {}
  }

  late final String _saleId;

  @override
  void initState() {
    super.initState();
    _saleId = DateTime.now().millisecondsSinceEpoch.toString();
    _loadProductNames();
  }

  Future<void> _payCash() async {
    if (widget.userId == null || widget.branchId == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Usuario o sucursal no definidos')));
      return;
    }
    final warehouseId = widget.warehouseId;
    if (warehouseId == null || warehouseId.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Almacén no definido')));
      return;
    }

    final total = widget.items.fold<double>(0.0, (p, e) => p + (e.price * e.quantity));
    final sale = Sale(
      id: _saleId,
      userId: widget.userId!,
      branchId: widget.branchId!,
      warehouseId: warehouseId,
      total: total,
      status: 'confirmed',
      paymentMethod: _method,
      items: widget.items,
    );
    setState(() => _working = true);
    try {
      final res = await sl.get<CreateSale>().call(sale);
      if (!mounted) {
        setState(() => _working = false);
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      var success = false;
      String? errorMessage;
      res.fold((f) {
        errorMessage = (f as dynamic).message?.toString() ?? f.toString();
      }, (r) {
        success = true;
      });
      if (errorMessage != null) {
        messenger.showSnackBar(SnackBar(content: Text('Error: $errorMessage')));
      }
      if (success) {
  messenger.showSnackBar(const SnackBar(content: Text('Venta creada correctamente')));
  _showSuccessAndClose();
      }
    } catch (e) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _verifyQrAndPay() async {
    // validate required metadata first
    if (widget.userId == null || widget.branchId == null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Usuario o sucursal no definidos')));
      return;
    }
    final warehouseId = widget.warehouseId;
    if (warehouseId == null || warehouseId.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Almacén no definido')));
      return;
    }

    setState(() => _working = true);
    try {
      // simulate verification delay
      await Future.delayed(const Duration(seconds: 1));

      final total = widget.items.fold<double>(0.0, (p, e) => p + (e.price * e.quantity));
      final sale = Sale(
        id: _saleId,
        userId: widget.userId!,
        branchId: widget.branchId!,
        warehouseId: warehouseId,
        total: total,
        status: 'confirmed',
        paymentMethod: _method,
        items: widget.items,
      );

      final res = await sl.get<CreateSale>().call(sale);
      if (!mounted) {
        setState(() => _working = false);
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      var success = false;
      String? errorMessage;
      res.fold((f) {
        errorMessage = (f as dynamic).message?.toString() ?? f.toString();
      }, (r) {
        success = true;
      });
      if (errorMessage != null) {
        messenger.showSnackBar(SnackBar(content: Text('Error: $errorMessage')));
      }
      if (success) {
  messenger.showSnackBar(const SnackBar(content: Text('Venta creada correctamente')));
  _showSuccessAndClose();
      }
    } catch (e) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _showSuccessAndClose() async {
    if (!mounted) return;
    // show a dialog with an animated scale transition, don't await it yet
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Pago exitoso',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (ctx, a1, a2) {
        // pageBuilder is required but we build in transitionBuilder
        return const SizedBox.shrink();
      },
      transitionBuilder: (ctx, animation, secondaryAnimation, child) {
        final scale = CurvedAnimation(parent: animation, curve: Curves.elasticOut).value;
        return Center(
          child: Opacity(
            opacity: animation.value,
            child: Transform.scale(
              scale: scale,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.check_circle, size: 96, color: Colors.green),
                    const SizedBox(height: 12),
                    const Text('Pago Exitoso', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            ),
          ),
        );
      },
    );

    // keep dialog visible for 1 second
    await Future.delayed(const Duration(seconds: 1));

    // dismiss dialog and navigate home
    if (!mounted) return;
    try {
      Navigator.of(context).pop(); // dismiss success dialog
    } catch (_) {}
    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;
    try {
      Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
    } catch (_) {
      if (!mounted) return;
      try {
        Navigator.of(context).pop();
        Navigator.of(context).pop();
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    final total = items.fold<double>(0.0, (p, e) => p + (e.price * e.quantity));
    return Scaffold(
      appBar: AppBar(title: const Text('Realizar Pago')),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(children: [
          // Confirmation summary
          Container(
            constraints: const BoxConstraints(maxHeight: 220),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8)),
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Resumen', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                ...items.map((it) {
                  final name = _productNameMap[it.productId] ?? it.productId;
                  final lineTotal = it.price * it.quantity;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Expanded(child: Text(name, overflow: TextOverflow.ellipsis)),
                      const SizedBox(width: 8),
                      Text('${it.quantity} x ${it.price.toStringAsFixed(2)}', style: const TextStyle(color: Colors.black54)),
                      const SizedBox(width: 12),
                      Text('${lineTotal.toStringAsFixed(2)} Bs.-', style: const TextStyle(fontWeight: FontWeight.w600)),
                    ]),
                  );
                }),
                const Divider(),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [Text('Total: ${total.toStringAsFixed(2)} Bs.-', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))]),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _method = 'efectivo'),
                child: Card(
                  elevation: _method == 'efectivo' ? 6 : 1,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: _method == 'efectivo' ? Theme.of(context).colorScheme.primary : Colors.transparent)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                    child: Row(children: [
                      const SizedBox(width: 8),
                      const Icon(Icons.attach_money, size: 28, color: Colors.green),
                      const SizedBox(width: 12),
                      const Expanded(child: Text('Efectivo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                      if (_method == 'efectivo') const Icon(Icons.check_circle, color: Colors.green)
                    ]),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _method = 'qr'),
                child: Card(
                  elevation: _method == 'qr' ? 6 : 1,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: _method == 'qr' ? Theme.of(context).colorScheme.primary : Colors.transparent)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                    child: Row(children: [
                      const SizedBox(width: 8),
                      const Icon(Icons.qr_code, size: 28, color: Colors.blueGrey),
                      const SizedBox(width: 12),
                      const Expanded(child: Text('QR', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                      if (_method == 'qr') const Icon(Icons.check_circle, color: Colors.blueGrey)
                    ]),
                  ),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          if (_method == 'efectivo') ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: Colors.green.shade700,
                  elevation: 6,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: _working ? null : _payCash,
                icon: _working ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.attach_money, color: Colors.white),
                label: _working ? const Text('Procesando...', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)) : Text('Pagar ${total.toStringAsFixed(2)} Bs.-', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                onPressed: _working ? null : () => Navigator.of(context).pop(false),
                child: const Text('Cancelar'),
              ),
            )
          ] else ...[
            // QR flow: show a textual payload and allow copy. If qr_flutter is available
            // a QR widget can be used here. For now we show a fallback payload view.
            Text('Total: ${total.toStringAsFixed(2)} Bs.-', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Expanded(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade300), borderRadius: BorderRadius.circular(8)),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    // Render QR image for payload
                    Builder(builder: (ctx) {
                      final payload = '$_saleId|${total.toStringAsFixed(2)}';
                      return Column(children: [
                        QrImageView(
                          data: payload,
                          size: 180,
                          gapless: false,
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            await Clipboard.setData(ClipboardData(text: payload));
                            if (!mounted) return;
                            messenger.showSnackBar(const SnackBar(content: Text('Payload copiado')));
                          },
                          icon: const Icon(Icons.copy),
                          label: const Text('Copiar código'),
                        )
                      ]);
                    }),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Escanee el código QR para completar el pago'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), backgroundColor: Colors.blueGrey.shade700, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                onPressed: _working ? null : _verifyQrAndPay,
                icon: _working ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.check, color: Colors.white),
                label: _working ? const Text('Verificando...', style: TextStyle(color: Colors.white)) : const Text('Verificar Pago QR', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                onPressed: _working ? null : () => Navigator.of(context).pop(false),
                child: const Text('Cancelar'),
              ),
            )
          ]
        ]),
      ),
    );
  }
}
