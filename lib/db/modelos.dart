import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// ===================== OBRAS =====================
class Obra {
  String id;
  String nombre;
  String? ubicacion;
  String? fechaInicio;
  String estado; // activa | pausada | finalizada
  String? fotoPath; // ruta local del archivo, nunca la imagen en sí

  Obra({
    String? id,
    required this.nombre,
    this.ubicacion,
    this.fechaInicio,
    this.estado = 'activa',
    this.fotoPath,
  }) : id = id ?? _uuid.v4();

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'ubicacion': ubicacion,
        'fecha_inicio': fechaInicio,
        'estado': estado,
        'foto_path': fotoPath,
      };

  factory Obra.fromMap(Map<String, dynamic> m) => Obra(
        id: m['id'],
        nombre: m['nombre'],
        ubicacion: m['ubicacion'],
        fechaInicio: m['fecha_inicio'],
        estado: m['estado'] ?? 'activa',
        fotoPath: m['foto_path'],
      );
}

/// ===================== PERSONAL =====================
class Personal {
  String id;
  String nombre;
  String? rol;
  bool activo;

  Personal({String? id, required this.nombre, this.rol, this.activo = true})
      : id = id ?? _uuid.v4();

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'rol': rol,
        'activo': activo ? 1 : 0,
      };

  factory Personal.fromMap(Map<String, dynamic> m) => Personal(
        id: m['id'],
        nombre: m['nombre'],
        rol: m['rol'],
        activo: m['activo'] == 1,
      );
}

/// ===================== CATEGORÍAS (lista cerrada) =====================
class Categoria {
  String id;
  String nombre;
  String? icono; // nombre de ícono de Flutter, ej. 'electrical_services'

  Categoria({String? id, required this.nombre, this.icono})
      : id = id ?? _uuid.v4();

  Map<String, dynamic> toMap() => {'id': id, 'nombre': nombre, 'icono': icono};

  factory Categoria.fromMap(Map<String, dynamic> m) => Categoria(
        id: m['id'],
        nombre: m['nombre'],
        icono: m['icono'],
      );
}

/// ===================== MATERIALES (catálogo global) =====================
class MaterialModel {
  String id;
  String nombre;
  String? unidad;
  double? precioUnitario;
  String? categoriaId;
  bool activo;

  MaterialModel({
    String? id,
    required this.nombre,
    this.unidad,
    this.precioUnitario,
    this.categoriaId,
    this.activo = true,
  }) : id = id ?? _uuid.v4();

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'unidad': unidad,
        'precio_unitario': precioUnitario,
        'categoria_id': categoriaId,
        'activo': activo ? 1 : 0,
      };

  factory MaterialModel.fromMap(Map<String, dynamic> m) => MaterialModel(
        id: m['id'],
        nombre: m['nombre'],
        unidad: m['unidad'],
        precioUnitario: (m['precio_unitario'] as num?)?.toDouble(),
        categoriaId: m['categoria_id'],
        activo: m['activo'] == 1,
      );
}

/// Material ya afiliado a una obra, con su stock calculado (no se guarda,
/// se arma en memoria a partir de MaterialesObra + Movimientos)
class MaterialConStock extends MaterialModel {
  double stockMinimo;
  double stockActual;

  MaterialConStock({
    required MaterialModel base,
    required this.stockMinimo,
    required this.stockActual,
  }) : super(
          id: base.id,
          nombre: base.nombre,
          unidad: base.unidad,
          precioUnitario: base.precioUnitario,
          categoriaId: base.categoriaId,
          activo: base.activo,
        );

  bool get stockBajo => stockActual <= stockMinimo;
}

/// ===================== MOVIMIENTOS (histórico append-only) =====================
class Movimiento {
  String id;
  String materialId;
  String obraId;
  String tipo; // entrada | salida
  double cantidad;
  String motivo; // consumo_obra | reabastecimiento | hallazgo | ajuste_inventario | perdida
  String fecha;

  Movimiento({
    String? id,
    required this.materialId,
    required this.obraId,
    required this.tipo,
    required this.cantidad,
    this.motivo = 'consumo_obra',
    required this.fecha,
  }) : id = id ?? _uuid.v4();

  Map<String, dynamic> toMap() => {
        'id': id,
        'material_id': materialId,
        'obra_id': obraId,
        'tipo': tipo,
        'cantidad': cantidad,
        'motivo': motivo,
        'fecha': fecha,
      };

  factory Movimiento.fromMap(Map<String, dynamic> m) => Movimiento(
        id: m['id'],
        materialId: m['material_id'],
        obraId: m['obra_id'],
        tipo: m['tipo'],
        cantidad: (m['cantidad'] as num).toDouble(),
        motivo: m['motivo'] ?? 'consumo_obra',
        fecha: m['fecha'],
      );
}

/// ===================== LIBRO DE OBRA =====================
class Asiento {
  String id;
  int numeroAsiento;
  String obraId;
  String tipo; // avance | retraso | accidente | consulta_tecnica | modificacion | orden
  String fecha;
  String? hora; // HH:MM
  String? zona;
  String? clima;
  double? cantidadEjecutada;
  String? unidadEjecutada;
  String? descripcion;
  String? textoGenerado;
  String? corrigeA;
  String? cerradoEn; // NULL = borrador editable; con fecha = inmutable

  Asiento({
    String? id,
    required this.numeroAsiento,
    required this.obraId,
    required this.tipo,
    required this.fecha,
    this.hora,
    this.zona,
    this.clima,
    this.cantidadEjecutada,
    this.unidadEjecutada,
    this.descripcion,
    this.textoGenerado,
    this.corrigeA,
    this.cerradoEn,
  }) : id = id ?? _uuid.v4();

  bool get estaAbierto => cerradoEn == null;

  Map<String, dynamic> toMap() => {
        'id': id,
        'numero_asiento': numeroAsiento,
        'obra_id': obraId,
        'tipo': tipo,
        'fecha': fecha,
        'hora': hora,
        'zona': zona,
        'clima': clima,
        'cantidad_ejecutada': cantidadEjecutada,
        'unidad_ejecutada': unidadEjecutada,
        'descripcion': descripcion,
        'texto_generado': textoGenerado,
        'corrige_a': corrigeA,
        'cerrado_en': cerradoEn,
      };

  factory Asiento.fromMap(Map<String, dynamic> m) => Asiento(
        id: m['id'],
        numeroAsiento: m['numero_asiento'],
        obraId: m['obra_id'],
        tipo: m['tipo'],
        fecha: m['fecha'],
        hora: m['hora'],
        zona: m['zona'],
        clima: m['clima'],
        cantidadEjecutada: (m['cantidad_ejecutada'] as num?)?.toDouble(),
        unidadEjecutada: m['unidad_ejecutada'],
        descripcion: m['descripcion'],
        textoGenerado: m['texto_generado'],
        corrigeA: m['corrige_a'],
        cerradoEn: m['cerrado_en'],
      );
}

/// Fila combinada para la tabla de materiales del panel de detalle de asiento
class MovimientoConMaterial {
  final Movimiento movimiento;
  final MaterialModel material;
  MovimientoConMaterial(this.movimiento, this.material);
}

/// ===================== PRESUPUESTO (estimado, inmutable) =====================
class PresupuestoPartida {
  String id;
  String obraId;
  String materialId;
  double cantidadEstimada;
  double precioUnitarioEstimado; // snapshot copiado al crear, nunca cambia
  String creadoEn;

  PresupuestoPartida({
    String? id,
    required this.obraId,
    required this.materialId,
    required this.cantidadEstimada,
    required this.precioUnitarioEstimado,
    required this.creadoEn,
  }) : id = id ?? _uuid.v4();

  Map<String, dynamic> toMap() => {
        'id': id,
        'obra_id': obraId,
        'material_id': materialId,
        'cantidad_estimada': cantidadEstimada,
        'precio_unitario_estimado': precioUnitarioEstimado,
        'creado_en': creadoEn,
      };

  factory PresupuestoPartida.fromMap(Map<String, dynamic> m) => PresupuestoPartida(
        id: m['id'],
        obraId: m['obra_id'],
        materialId: m['material_id'],
        cantidadEstimada: (m['cantidad_estimada'] as num).toDouble(),
        precioUnitarioEstimado: (m['precio_unitario_estimado'] as num).toDouble(),
        creadoEn: m['creado_en'],
      );
}