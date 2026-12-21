import 'package:fl_clash/common/mitm_network.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/database.dart';
import 'package:fl_clash/providers/mitm.dart';
import 'package:fl_clash/providers/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod/riverpod.dart';

import '../helpers/test_profiles.dart';

void main() {
  test('VPN DNS advertising follows the active profile DNS switch', () async {
    final container = ProviderContainer(
      overrides: [profilesProvider.overrideWith(TestProfiles.new)],
    );
    addTearDown(container.dispose);
    final profiles = container.read(profilesProvider.notifier) as TestProfiles;
    final custom = Profile.custom(label: 'Custom').copyWith(id: 1);
    final normal = Profile.normal(label: 'Normal').copyWith(id: 2);
    profiles.replace([custom, normal]);

    expect(
      (await container.read(vpnOptionsProvider.future)).dnsEnable,
      isFalse,
    );

    container.read(currentProfileIdProvider.notifier).value = normal.id;
    expect((await container.read(vpnOptionsProvider.future)).dnsEnable, isTrue);

    container.read(currentProfileIdProvider.notifier).value = custom.id;
    expect((await container.read(vpnOptionsProvider.future)).dnsEnable, isTrue);

    profiles.put(
      custom.copyWith(
        overrides: custom.overrides.copyWith(
          dnsOverrideKeys: {
            ...custom.overrides.dnsOverrideKeys,
            DnsOverrideKey.enable,
          },
          dns: custom.overrides.dns.copyWith(enable: false),
        ),
      ),
    );
    expect(
      (await container.read(vpnOptionsProvider.future)).dnsEnable,
      isFalse,
    );

    profiles.put(
      custom.copyWith(
        overrides: custom.overrides.copyWith(
          dnsOverrideKeys: {
            ...custom.overrides.dnsOverrideKeys,
            DnsOverrideKey.enable,
          },
          dns: custom.overrides.dns.copyWith(enable: true),
        ),
      ),
    );
    expect((await container.read(vpnOptionsProvider.future)).dnsEnable, isTrue);
  });

  test('VPN route exclusions honor a module replacement', () async {
    final container = ProviderContainer(
      overrides: [
        mitmModuleNetworkProvider.overrideWith(
          (ref) async => const MitmNetwork(
            routeExcludeAddress: MitmListEdit(
              replace: true,
              before: ['10.0.0.0/8'],
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container
        .read(patchClashConfigProvider.notifier)
        .update(
          (state) => state.copyWith(
            tun: state.tun.copyWith(routeExcludeAddress: ['192.168.0.0/16']),
          ),
        );

    expect(await container.read(vpnRouteExcludeAddressProvider.future), [
      '10.0.0.0/8',
    ]);
  });
}
