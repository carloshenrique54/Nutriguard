import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../widgets/custom_end_drawer.dart';
import '../../services/supabase_service.dart';
import '../../models/models.dart';
import '../../widgets/animated_components.dart';
import '../../widgets/watermark_background.dart';
import '../../services/admin_context_service.dart';
import '../../widgets/confirmation_dialog.dart';
import '../../widgets/responsive_layout.dart';

class ListarFrotasScreen extends StatefulWidget {
  const ListarFrotasScreen({super.key});

  @override
  State<ListarFrotasScreen> createState() => _ListarFrotasScreenState();
}

class _ListarFrotasScreenState extends State<ListarFrotasScreen> {
  final SupabaseService _supabase = SupabaseService();
  bool _isLoading = true;
  List<FrotaModel> _frotas = [];
  Map<String, String> _gerentesNomes = {};
  Map<String, int> _deviceCounts = {};
  String _userRole = '';
  bool _hasDevices = true;

  @override
  void initState() {
    super.initState();
    _checkAccess();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    
    try {
      final currentUserId = _supabase.currentUser?.id;
      if (currentUserId != null) {
        final perfil = await _supabase.getUsuarioPerfil(currentUserId);
        if (perfil != null) _userRole = perfil.role;
      }

      if (_userRole == 'admin') {
        AdminContextService().clearAll();
      }

      final frotasFuture = _userRole == 'gerente' && currentUserId != null
          ? _supabase.getFrotasByGerente(currentUserId)
          : _supabase.getFrotas();
      final dispositivosFuture = _supabase.getDispositivos();
      final res = await Future.wait([frotasFuture, dispositivosFuture]);

      final frotas = res[0] as List<FrotaModel>;
      final dispositivos = res[1] as List<DispositivoModel>;

      final Map<String, String> gerentesMap = {};
      final Map<String, int> countsMap = {};

      final gerenteIds = frotas.map((f) => f.idGerente).whereType<String>().toSet();
      final perfilEntries = await Future.wait(
        gerenteIds.map((gid) async {
          final p = await _supabase.getUsuarioPerfil(gid);
          return MapEntry(gid, p?.nome ?? 'Sem Gerente');
        }),
      );
      final perfilMap = Map.fromEntries(perfilEntries);

      for (var f in frotas) {
        gerentesMap[f.id] = (f.idGerente != null ? perfilMap[f.idGerente] : null) ?? 'Sem Gerente';
        countsMap[f.id] = dispositivos.where((d) => d.idFrota == f.id).length;
      }

      if (mounted) {
        setState(() {
          _frotas = frotas;
          _gerentesNomes = gerentesMap;
          _deviceCounts = countsMap;
          _hasDevices = dispositivos.isNotEmpty;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Erro ao buscar frotas: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _checkAccess() async {
    final currentUserId = _supabase.currentUser?.id;
    if (currentUserId == null) {
      if (mounted) Navigator.pushReplacementNamed(context, '/login');
      return;
    }
    final perfil = await _supabase.getUsuarioPerfil(currentUserId);
    final role = perfil?.role ?? '';
    
    final List<String> allowedRoles = ['admin', 'gerente'];

    if (!allowedRoles.contains(role)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Acesso negado para seu perfil', style: TextStyle(color: Colors.white)), backgroundColor: Colors.red),
        );
        Navigator.pushReplacementNamed(context, '/dashboard-veiculo');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF2E0),
      body: WatermarkBackground(
        child: SafeArea(
          child: ResponsiveContentWrapper(
            maxWidth: ResponsiveBreakpoints.maxContentWidth,
            child: Padding(
              padding: const EdgeInsets.only(left: 16.0, top: 16.0, right: 16.0),
              child: Column(
                children: [
                  // 1. CABEÇALHO
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Flexible(
                              child: Text(
                                'Frotas',
                                style: TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFC23147),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFC23147),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                (_userRole == 'admin' || _userRole == 'adm') ? 'ADM' : _userRole.toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Builder(
                        builder: (ctx) => GestureDetector(
                          onTap: () => CustomEndDrawer.showMenu(
                            context,
                            userRoleOverride: _userRole.isNotEmpty ? _userRole : null,
                            hasFleetsOverride: _frotas.isNotEmpty,
                            hasDevicesOverride: _hasDevices,
                          ),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Image.asset(
                              'assets/images/logo.png',
                              width: 38,
                              height: 38,
                              color: const Color(0xFFC23147),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 24),

                // 2. LISTA DE Frotas
                Expanded(
                  child: RefreshIndicator(
                    color: const Color(0xFFC23147),
                    onRefresh: () async {
                      HapticFeedback.lightImpact();
                      await _fetchData();
                    },
                    child: _isLoading
                        ? ListView.builder(
                            itemCount: 4,
                            itemBuilder: (context, index) => const Padding(
                              padding: EdgeInsets.only(bottom: 16.0),
                              child: ShimmerEffect(
                                width: double.infinity,
                                height: 120,
                                borderRadius: 12,
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 100),
                            itemCount: _frotas.length,
                            itemBuilder: (context, index) {
                              final fleet = _frotas[index];
                              final gerenteName = _gerentesNomes[fleet.id] ?? 'Sem Gerente';
                              final deviceCount = _deviceCounts[fleet.id] ?? 0;

                              return AnimatedListItem(
                                index: index,
                                child: Dismissible(
                                  key: Key(fleet.id),
                                  direction: DismissDirection.horizontal,
                                  confirmDismiss: (direction) async {
                                    HapticFeedback.mediumImpact();
                                    if (direction == DismissDirection.endToStart) {
                                      // Só o ADM exclui frotas (o gerente apenas vê a sua).
                                      if (_userRole != 'admin') return false;
                                      return await _showDeleteDialog(context, fleet);
                                    } else {
                                      // Edit Action
                                      if (_userRole == 'admin' || _userRole == 'adm') {
                                        final res = await Navigator.pushNamed(context, '/editar-frota', arguments: fleet);
                                        if (res == true || mounted) _fetchData();
                                      }
                                      return false;
                                    }
                                  },
                                  background: Container(
                                    alignment: Alignment.centerLeft,
                                    padding: const EdgeInsets.symmetric(horizontal: 20),
                                    margin: const EdgeInsets.only(bottom: 16),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF8DB600),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.edit, color: Colors.white),
                                  ),
                                  secondaryBackground: Container(
                                    alignment: Alignment.centerRight,
                                    padding: const EdgeInsets.symmetric(horizontal: 20),
                                    margin: const EdgeInsets.only(bottom: 16),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFC23147),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.delete, color: Colors.white),
                                  ),
                                  child: FleetCard(
                                    fleet: fleet,
                                    gerenteName: gerenteName,
                                    deviceCount: deviceCount,
                                    onEdit: (_userRole == 'admin' || _userRole == 'adm')
                                        ? () async {
                                            HapticFeedback.lightImpact();
                                            final res = await Navigator.pushNamed(context, '/editar-frota', arguments: fleet);
                                            if (res == true || mounted) _fetchData();
                                          }
                                        : null,
                                    onDelete: _userRole == 'admin'
                                        ? () {
                                            HapticFeedback.mediumImpact();
                                            _showDeleteDialog(context, fleet);
                                          }
                                        : null,
                                    onTap: () {
                                      if (_userRole == 'admin') {
                                        AdminContextService().setFrota(fleet);
                                      }
                                      Navigator.pushNamed(context, '/dashboard-frota', arguments: fleet);
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ),
              ],
            ),
          ),
          ),
        ),
      ),
    );
  }

  Future<bool?> _showDeleteDialog(BuildContext context, FrotaModel fleet) async {
    final confirmed = await showDeleteConfirmationModal(
      context: context,
      title: 'Excluir Frota',
      itemName: fleet.nome ?? 'Frota',
      itemDetail: 'Todos os veículos vinculados a esta frota serão desassociados.',
      itemIcon: Icons.folder_outlined,
    );

    if (confirmed == true && context.mounted) {
      try {
        await _supabase.deleteFrota(fleet.id);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Frota "${fleet.nome ?? "Frota"}" removida com sucesso!', style: const TextStyle(color: Colors.white)),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            ),
          );
          _fetchData();
        }
        return true;
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erro ao excluir: $e', style: const TextStyle(color: Colors.white)),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            ),
          );
        }
        return false;
      }
    }
    return false;
  }
}

class FleetCard extends StatelessWidget {
  final FrotaModel fleet;
  final String gerenteName;
  final int deviceCount;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback onTap;
  final VoidCallback? onTapVehicles;

  const FleetCard({
    super.key,
    required this.fleet,
    required this.gerenteName,
    required this.deviceCount,
    this.onEdit,
    this.onDelete,
    required this.onTap,
    this.onTapVehicles,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000), // Sombra muito difusa
            blurRadius: 20,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Hero(
                  tag: 'fleet_icon_${fleet.id}',
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFC8E569),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.fire_truck_outlined,
                      color: Color(0xFF333333),
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Hero(
                        tag: 'fleet_title_${fleet.id}',
                        child: Material(
                          color: Colors.transparent,
                          child: Text(
                            fleet.nome ?? 'Sem Nome',
                            style: const TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              height: 1.2,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Gerente: $gerenteName',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      // Quantidade de veículos (toque abre a lista da frota).
                      GestureDetector(
                        onTap: () {
                          if (onTapVehicles != null) {
                            onTapVehicles!();
                          } else {
                            Navigator.pushNamed(context, '/listar-dispositivos', arguments: fleet);
                          }
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.local_shipping_outlined, size: 13, color: Colors.grey.shade700),
                            const SizedBox(width: 4),
                            AnimatedCounterText(
                              value: deviceCount,
                              suffix: deviceCount == 1 ? ' veículo' : ' veículos',
                              style: TextStyle(
                                color: Colors.grey.shade800,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (onEdit != null) ...[
                          IconButton(
                            icon: const Icon(Icons.edit_outlined, color: Color(0xFF4A4A4A), size: 20),
                            onPressed: onEdit,
                            constraints: const BoxConstraints(),
                            padding: EdgeInsets.zero,
                          ),
                          const SizedBox(width: 8),
                        ],
                        if (onDelete != null)
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Color(0xFFC23147), size: 20),
                            onPressed: onDelete,
                            constraints: const BoxConstraints(),
                            padding: EdgeInsets.zero,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Material(
                      color: const Color(0xFFC23147),
                      borderRadius: BorderRadius.circular(6),
                      child: InkWell(
                        onTap: onTap,
                        borderRadius: BorderRadius.circular(6),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: Text(
                            'Ver frota',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
