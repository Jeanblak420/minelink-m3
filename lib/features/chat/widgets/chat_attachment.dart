import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flutter_application_1/core/design/tokens/m3/ml_shape.dart';
import 'package:flutter_application_1/core/design/tokens/m3/ml_typography.dart';
import 'package:flutter_application_1/features/chat/models/messaging_models.dart';
import 'package:flutter_application_1/features/chat/services/attachment_url.dart';

/// A chat message's attachment: an image thumbnail or a file chip, signed
/// against its private bucket, or a stated "unavailable" chip.
///
/// ONE implementation for every surface that shows a message (shared review
/// F16/F17, 2026-12-14). It lived privately inside the chat dock, and the
/// full Messages screen's bubble never drew an attachment at all — a photo or
/// file sent from the dock arrived there as an empty bubble.
///
/// P3-52 / P3-53 (client ruling 3, 2026-08-12): `fileUrl` holds a
/// bucket-qualified object path, not a URL; both attachment buckets are
/// private, so it is signed before anything can open it. A null result means
/// the viewer is not a participant, or the object is gone — rendered as a
/// stated chip rather than a broken image, the rule P10-D2 set for POD photos.
class ChatAttachment extends StatelessWidget {
  const ChatAttachment({super.key, required this.message, required this.fg});

  final ChatMessage message;

  /// The bubble's ink, so the chip reads on either side's bubble.
  final Color fg;

  @override
  Widget build(BuildContext context) {
    final settled = settledAttachmentUrl(message.fileUrl);
    if (settled.known) {
      return settled.url == null
          ? _placeholder(context, spinner: false)
          : _body(context, settled.url!);
    }
    return FutureBuilder<String?>(
      future: resolveAttachmentUrlCached(message.fileUrl),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return _placeholder(context, spinner: true);
        }
        final url = snap.data;
        if (url == null) return _placeholder(context, spinner: false);
        return _body(context, url);
      },
    );
  }

  Widget _placeholder(BuildContext context, {required bool spinner}) =>
      Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: fg.withValues(alpha: 0.10),
          borderRadius: MlShape.radiusMedium,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The same 22px slot the resolved chip's file icon takes, so the
            // chip does not change height when the link resolves. It did, by
            // 2px: a thread scrolled to its bottom while a chip was loading
            // ended 2px short of it, and which state a render caught moved
            // the whole picture.
            SizedBox(
              width: 22,
              height: 22,
              child: Center(
                child: spinner
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: fg.withValues(alpha: 0.5)),
                      )
                    : Icon(Icons.lock_outline,
                        size: 18, color: fg.withValues(alpha: 0.7)),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                spinner
                    ? (message.fileName ?? 'Attachment')
                    : 'Attachment unavailable',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.mlText.titleSmall.copyWith(
                  color: fg.withValues(alpha: spinner ? 1 : 0.7),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _body(BuildContext context, String url) {
    if (message.fileType == 'image') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: ClipRRect(
          borderRadius: MlShape.radiusMedium,
          child: GestureDetector(
            onTap: () =>
                launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240, maxHeight: 220),
              child: CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (c, _) => Container(
                  width: 200,
                  height: 140,
                  color: fg.withValues(alpha: 0.08),
                  alignment: Alignment.center,
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: fg.withValues(alpha: 0.5)),
                  ),
                ),
                errorWidget: (c, _, _) => Container(
                  width: 200,
                  height: 100,
                  color: fg.withValues(alpha: 0.08),
                  alignment: Alignment.center,
                  child: Icon(Icons.broken_image_outlined,
                      color: fg.withValues(alpha: 0.5)),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return GestureDetector(
      onTap: () =>
          launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: fg.withValues(alpha: 0.10),
          borderRadius: MlShape.radiusMedium,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.insert_drive_file_outlined, size: 22, color: fg),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                message.fileName ?? 'File',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.mlText.titleSmall.copyWith(color: fg),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.download_rounded,
                size: 18, color: fg.withValues(alpha: 0.7)),
          ],
        ),
      ),
    );
  }
}
