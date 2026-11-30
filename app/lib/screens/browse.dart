import 'package:flutter/material.dart';
import '../config/brand.dart';
import '../data/repository.dart';
import '../i18n.dart';

class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key});
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.asset(Brand.logoAsset, width: 46, height: 46, fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const Icon(Icons.home_filled, size: 46, color: Brand.primary)),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(i18n.isAr ? Brand.nameAr : Brand.nameEn,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Brand.primary)),
          Text(i18n.t('app_tagline'), style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        ]),
      ),
    ]);
  }
}

class HomeScreen extends StatelessWidget {
  final CareRepository repo;
  const HomeScreen({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return ListView(padding: const EdgeInsets.all(16), children: [
      const BrandHeader(),
      const SizedBox(height: 16),
      TextField(
        readOnly: true,
        decoration: InputDecoration(
          hintText: i18n.t('search_hint'),
          prefixIcon: const Icon(Icons.search),
        ),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Brand.navy, Brand.primary, Brand.medicalBlue]),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i18n.t('mock_banner'),
                  style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(ar ? Brand.coverageAr : Brand.coverageEn,
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ]),
          ),
          const Icon(Icons.home_work, color: Colors.white, size: 44),
        ]),
      ),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
          child: _ActionTile(
            color: Brand.heartRed, icon: Icons.emergency, label: i18n.t('emergency'),
            onTap: () {},
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ActionTile(
            color: Brand.medicalBlue, icon: Icons.video_call, label: i18n.t('online_doctor'),
            onTap: () {},
          ),
        ),
      ]),
      const SizedBox(height: 20),
      Text(i18n.t('our_services'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      FutureBuilder<List<ServiceCategory>>(
        future: repo.categories(),
        builder: (context, snap) {
          final cats = snap.data ?? const <ServiceCategory>[];
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.05),
            itemCount: cats.length,
            itemBuilder: (context, i) {
              final c = cats[i];
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => CategoryScreen(repo: repo, category: c))),
                child: Card(child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: Brand.softBlue,
                      child: Icon(c.icon, color: Brand.primary, size: 28),
                    ),
                    const SizedBox(height: 10),
                    Text(c.name(ar), textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  ]),
                )),
              );
            },
          );
        },
      ),
    ]);
  }
}

class _ActionTile extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ActionTile({required this.color, required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: color, borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16), onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
          ]),
        ),
      ),
    );
  }
}

class CategoryScreen extends StatelessWidget {
  final CareRepository repo;
  final ServiceCategory category;
  const CategoryScreen({super.key, required this.repo, required this.category});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: AppBar(title: Text(category.name(ar))),
      body: FutureBuilder<List<ServiceItem>>(
        future: repo.servicesFor(category.id),
        builder: (context, snap) {
          final items = snap.data ?? const <ServiceItem>[];
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final s = items[i];
              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(14),
                  leading: CircleAvatar(
                    backgroundColor: Brand.softBlue,
                    child: Icon(category.icon, color: Brand.primary),
                  ),
                  title: Text(s.name(ar), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(s.desc(ar)),
                  trailing: const Icon(Icons.arrow_back_ios, size: 16),
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => ServiceDetailScreen(repo: repo, service: s, category: category))),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class ServiceDetailScreen extends StatelessWidget {
  final CareRepository repo;
  final ServiceItem service;
  final ServiceCategory category;
  const ServiceDetailScreen({super.key, required this.repo, required this.service, required this.category});

  @override
  Widget build(BuildContext context) {
    final ar = i18n.isAr;
    return Scaffold(
      appBar: AppBar(title: Text(service.name(ar))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(
          height: 150,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Brand.primary, Brand.medicalBlue]),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(category.icon, color: Colors.white, size: 64),
        ),
        const SizedBox(height: 16),
        Text(service.name(ar), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(service.desc(ar), style: TextStyle(color: Colors.grey.shade700, height: 1.5)),
        const SizedBox(height: 12),
        Row(children: [
          const Icon(Icons.payments, color: Brand.primary, size: 20),
          const SizedBox(width: 6),
          Text(i18n.t('starting_from'), style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.send),
          label: Text(i18n.t('order_now')),
        ),
      ]),
    );
  }
}
