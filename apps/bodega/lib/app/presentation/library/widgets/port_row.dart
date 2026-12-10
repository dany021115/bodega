import 'package:bodega/app/shared/text/ports_text.dart';
import 'package:bodega/app/shared/widgets/status_chip.dart';
import 'package:bodega/device/helpers/app_toast.dart';
import 'package:bodega/device/theme/spacing.dart';
import 'package:bodega/device/theme/typography.dart';
import 'package:bodega/domain/entities/port_socket.dart';
import 'package:bodega/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// One socket of the ports dialog (AP9): its protocol, its ends and its TCP
/// state. A listening TCP socket can be opened in the browser and its address
/// copied (AP10); [lan] is this computer's LAN addresses, for the copy.
class PortRow extends StatelessWidget {
  final PortSocket socket;
  final List<String> lan;

  const PortRow({super.key, required this.socket, this.lan = const []});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final styles = AppTextStyle(context);
    final colors = Theme.of(context).colorScheme;
    final remote = socket.remote;
    final state = socket.state;
    final copy = socket.copyText(lan);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: StatusChip(
                label: protocolText(socket.protocol),
                color: socket.protocol == PortProtocol.tcp
                    ? colors.primary
                    : colors.tertiary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: SelectableText(
              remote == null ? socket.local : '${socket.local} → $remote',
              style: styles.mono,
            ),
          ),
          if (state != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(tcpStateText(state), style: styles.caption),
          ],
          if (socket.listening) ...[
            const SizedBox(width: AppSpacing.xs),
            IconButton(
              tooltip: l10n.portsOpenBrowser,
              icon: Icon(
                Icons.open_in_browser_rounded,
                semanticLabel: l10n.portsOpenBrowser,
              ),
              onPressed: () => launchUrl(socket.browserUri),
            ),
            IconButton(
              tooltip: l10n.portsCopy(copy),
              icon: Icon(
                Icons.copy_rounded,
                semanticLabel: l10n.portsCopy(copy),
              ),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: copy));
                if (context.mounted) {
                  AppToast.success(context, l10n.commonCopied);
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}
