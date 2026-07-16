import 'package:flutter/material.dart';
import '../../tema/tema_app.dart';
import 'mi_inventario_tab.dart';
import 'catalogo_global_tab.dart';

class InventarioScreen extends StatefulWidget {
  final String? obraId;
  const InventarioScreen({super.key, required this.obraId});

  @override
  State<InventarioScreen> createState() => _InventarioScreenState();
}

class _InventarioScreenState extends State<InventarioScreen> {
  int _subTab = 0; // 0 = Mi inventario, 1 = Catálogo global
  final _claveMiInventario = GlobalKey<MiInventarioTabState>();

  @override
  Widget build(BuildContext context) {
    if (widget.obraId == null) {
      return const Center(
        child: Text(
          'Selecciona una obra primero.',
          style: TextStyle(color: ColoresApp.tintaSuave),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: _BotonSubTab(
                  texto: 'Mi inventario',
                  activo: _subTab == 0,
                  onTap: () => setState(() => _subTab = 0),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _BotonSubTab(
                  texto: 'Catálogo global',
                  activo: _subTab == 1,
                  onTap: () => setState(() => _subTab = 1),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _subTab == 0
              ? MiInventarioTab(key: _claveMiInventario, obraId: widget.obraId!)
              : CatalogoGlobalTab(
                  obraId: widget.obraId!,
                  // al afiliar un material desde el catálogo, refresca
                  // la lista de "Mi inventario" para que ya aparezca
                  alAfiliarMaterial: () => _claveMiInventario.currentState?.recargar(),
                ),
        ),
      ],
    );
  }
}

class _BotonSubTab extends StatelessWidget {
  final String texto;
  final bool activo;
  final VoidCallback onTap;

  const _BotonSubTab({required this.texto, required this.activo, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: activo ? ColoresApp.tinta : ColoresApp.papelAlto,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: ColoresApp.linea),
        ),
        child: Text(
          texto,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: activo ? Colors.white : ColoresApp.tintaSuave,
          ),
        ),
      ),
    );
  }
}
