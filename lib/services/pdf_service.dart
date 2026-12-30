import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Génère le livre d'or complet en PDF élégant, prêt à partager ou imprimer.
class PdfService {
  static Future<Uint8List> buildGuestbook({
    required BirthdayEvent event,
    required List<GuestMessage> messages,
    required DateTime generatedAt,
    AppTheme? appTheme,
  }) async {
    final theme = appTheme ?? AppTheme.byId(event.themeId);
    final frauncesData = await rootBundle.load('assets/fonts/Fraunces.ttf');
    final frauncesItalicData =
        await rootBundle.load('assets/fonts/Fraunces-Italic.ttf');
    final manropeData = await rootBundle.load('assets/fonts/Manrope.ttf');

    final fraunces = pw.Font.ttf(frauncesData);
    final frauncesItalic = pw.Font.ttf(frauncesItalicData);
    final manrope = pw.Font.ttf(manropeData);

    final doc = pw.Document(
      title: 'Livre d\'or — ${event.name}',
      author: 'Souffle',
      creator: 'Souffle · livre d\'or téléphonique',
      subject: 'Livre d\'or d\'anniversaire de ${event.name}',
    );

    final themeData = pw.ThemeData.withFont(
      base: manrope,
      bold: manrope,
      italic: frauncesItalic,
      boldItalic: frauncesItalic,
    );

    final papers = theme.papers;
    final ink = _pc(AppTheme.ink);
    final inkSoft = _pc(AppTheme.inkSoft);
    final cream = _pc(AppTheme.cream);
    final accent = _pc(theme.accent);
    final sun = _pc(theme.sun);

    final stats = _Stats.from(messages);

    // ------------------------------------------------------------------ Couverture
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        theme: themeData,
        build: (ctx) => pw.Stack(
          children: [
            pw.Positioned.fill(
              child: pw.CustomPaint(
                painter: (canvas, size) => _paintCover(
                  canvas,
                  size,
                  theme: theme,
                ),
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(48, 108, 48, 44),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    children: [
                      pw.Text(
                        'Souffle',
                        style: pw.TextStyle(
                          font: frauncesItalic,
                          fontSize: 24,
                          color: cream,
                        ),
                      ),
                      pw.Spacer(),
                      pw.Text(
                        'Livre d\'or · ${formatFullDate(generatedAt)}',
                        style: pw.TextStyle(
                          font: manrope,
                          fontSize: 9.5,
                          color: cream,
                        ),
                      ),
                    ],
                  ),
                  pw.Spacer(flex: 3),
                  pw.Text(
                    'Joyeux',
                    style: pw.TextStyle(
                      font: frauncesItalic,
                      fontSize: 44,
                      color: _pc(theme.sun),
                    ),
                  ),
                  pw.Text(
                    'anniversaire,',
                    style: pw.TextStyle(
                      font: fraunces,
                      fontSize: 40,
                      color: cream,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    event.name,
                    style: pw.TextStyle(
                      font: frauncesItalic,
                      fontSize: 70,
                      color: cream,
                    ),
                  ),
                  pw.SizedBox(height: 14),
                  pw.Row(
                    children: [
                      if (event.age != null) ...[
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: pw.BoxDecoration(
                            color: sun,
                            borderRadius: pw.BorderRadius.circular(20),
                          ),
                          child: pw.Text(
                            '${event.age} ans',
                            style: pw.TextStyle(
                              font: manrope,
                              fontSize: 13,
                              color: ink,
                            ),
                          ),
                        ),
                        pw.SizedBox(width: 10),
                      ],
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: pw.BoxDecoration(
                          borderRadius: pw.BorderRadius.circular(20),
                          border: pw.Border.all(color: cream, width: 0.8),
                        ),
                        child: pw.Text(
                          formatPartyDate(event.date),
                          style: pw.TextStyle(
                            font: manrope,
                            fontSize: 11.5,
                            color: cream,
                          ),
                        ),
                      ),
                    ],
                  ),
                  pw.Spacer(flex: 2),
                  if (event.hostMessage.trim().isNotEmpty) ...[
                    pw.Container(
                      padding: const pw.EdgeInsets.only(left: 14),
                      decoration: pw.BoxDecoration(
                        border: pw.Border(
                          left: pw.BorderSide(color: accent, width: 3),
                        ),
                      ),
                      child: pw.Text(
                        guillemets(event.hostMessage.trim()),
                        style: pw.TextStyle(
                          font: frauncesItalic,
                          fontSize: 15,
                          lineSpacing: 4,
                          color: cream,
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 26),
                  ],
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: pw.BoxDecoration(
                      color: _pc(theme.surface),
                      borderRadius: pw.BorderRadius.circular(14),
                    ),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        _coverStat('Dédicaces', '${stats.total}', cream, sun,
                            fraunces, manrope),
                        _coverStat('Messages vocaux', '${stats.voices}', cream,
                            sun, fraunces, manrope),
                        _coverStat('Coups de cœur', '${stats.favorites}', cream,
                            sun, fraunces, manrope),
                        _coverStat(
                          'Durée de voix',
                          stats.totalAudio > 0
                              ? formatTotalDuration(stats.totalAudio)
                              : '—',
                          cream,
                          sun,
                          fraunces,
                          manrope,
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 18),
                  pw.Text(
                    'Le livre d\'or qui se raconte à voix haute.',
                    style: pw.TextStyle(
                      font: manrope,
                      fontSize: 9.5,
                      color: cream,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    // -------------------------------------------------------------- Dédicaces
    final quoteStyle = pw.TextStyle(
      font: fraunces,
      fontSize: 12.5,
      lineSpacing: 4.2,
      color: ink,
    );

    doc.addPage(
      pw.MultiPage(
        maxPages: 400,
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(42, 58, 42, 46),
          theme: themeData,
          buildBackground: (ctx) => pw.FullPage(
            ignoreMargins: true,
            child: pw.Container(color: _pc(const Color(0xFFFFF9EE))),
          ),
        ),
        header: (ctx) => pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 14),
          child: pw.Row(
            children: [
              pw.Text(
                'Souffle',
                style: pw.TextStyle(
                  font: frauncesItalic,
                  fontSize: 18,
                  color: accent,
                ),
              ),
              pw.Spacer(),
              pw.Text(
                'Livre d\'or de ${event.name}',
                style: pw.TextStyle(font: manrope, fontSize: 9, color: inkSoft),
              ),
            ],
          ),
        ),
        footer: (ctx) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 12),
          child: pw.Row(
            children: [
              pw.Text(
                'Souffle · ${formatPartyDate(event.date)}',
                style: pw.TextStyle(font: manrope, fontSize: 8.5, color: inkSoft),
              ),
              pw.Spacer(),
              pw.Text(
                '${ctx.pageNumber} / ${ctx.pagesCount}',
                style: pw.TextStyle(font: manrope, fontSize: 8.5, color: inkSoft),
              ),
            ],
          ),
        ),
        build: (ctx) {
          final widgets = <pw.Widget>[];
          if (messages.isEmpty) {
            widgets.add(
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Le livre est encore vierge',
                    style: pw.TextStyle(
                      font: frauncesItalic,
                      fontSize: 30,
                      color: ink,
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Text(
                    'Aucune dédicace n\'a encore été déposée pour ${event.name}.',
                    style: pw.TextStyle(font: manrope, fontSize: 12, color: inkSoft),
                  ),
                ],
              ),
            );
            return widgets;
          }

          widgets.add(
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Les dédicaces',
                        style: pw.TextStyle(
                          font: frauncesItalic,
                          fontSize: 32,
                          color: ink,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        '${pluralize(stats.total, 'message')} laissés avec le cœur pour ${event.name}.',
                        style: pw.TextStyle(
                          font: manrope,
                          fontSize: 11,
                          color: inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Container(
                  width: 34,
                  height: 34,
                  decoration: pw.BoxDecoration(
                    color: sun,
                    borderRadius: pw.BorderRadius.circular(17),
                  ),
                ),
              ],
            ),
          );
          widgets.add(pw.SizedBox(height: 18));

          var index = 0;
          for (final m in messages) {
            index++;
            final paper = papers[m.paperIndex % papers.length];
            final badgeColors = [
              theme.accent,
              theme.pop1,
              theme.pop2,
              theme.pop3,
              theme.sun,
            ];
            final badge = badgeColors[index % badgeColors.length];
            widgets.add(
              pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 11),
                padding: const pw.EdgeInsets.fromLTRB(14, 13, 16, 14),
                decoration: pw.BoxDecoration(
                  color: _pc(paper),
                  borderRadius: pw.BorderRadius.circular(14),
                ),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: 32,
                      height: 32,
                      alignment: pw.Alignment.center,
                      decoration: pw.BoxDecoration(
                        color: _pc(badge),
                        shape: pw.BoxShape.circle,
                      ),
                      child: pw.Text(
                        initialOf(m.author),
                        style: pw.TextStyle(
                          font: manrope,
                          fontSize: 13,
                          color: ink,
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 11),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Row(
                            children: [
                              pw.Text(
                                safeName(m.author),
                                style: pw.TextStyle(
                                  font: fraunces,
                                  fontSize: 12.5,
                                  color: ink,
                                ),
                              ),
                              pw.SizedBox(width: 7),
                              pw.Text(
                                timeAgo(m.createdAt, now: generatedAt),
                                style: pw.TextStyle(
                                  font: manrope,
                                  fontSize: 9.5,
                                  color: inkSoft,
                                ),
                              ),
                            ],
                          ),
                          pw.SizedBox(height: 5),
                          if (m.isVoice)
                            pw.Container(
                              padding: const pw.EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: pw.BoxDecoration(
                                color: _pc(AppTheme.ink.withValues(alpha: 0.07)),
                                borderRadius: pw.BorderRadius.circular(9),
                              ),
                              child: pw.Row(
                                mainAxisSize: pw.MainAxisSize.min,
                                children: [
                                  pw.Container(
                                    width: 9,
                                    height: 9,
                                    decoration: pw.BoxDecoration(
                                      color: accent,
                                      shape: pw.BoxShape.circle,
                                    ),
                                  ),
                                  pw.SizedBox(width: 7),
                                  pw.Text(
                                    'Message vocal · ${formatMs(m.audioDurationMs)}',
                                    style: pw.TextStyle(
                                      font: manrope,
                                      fontSize: 10.5,
                                      color: ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (m.text != null && m.text!.trim().isNotEmpty) ...[
                            if (m.isVoice) pw.SizedBox(height: 7),
                            pw.Text(typo(m.text!.trim()), style: quoteStyle),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          widgets.add(pw.SizedBox(height: 14));
          widgets.add(
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 18,
              ),
              decoration: pw.BoxDecoration(
                color: _pc(AppTheme.ink),
                borderRadius: pw.BorderRadius.circular(16),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Avec tout notre amour',
                    style: pw.TextStyle(
                      font: frauncesItalic,
                      fontSize: 20,
                      color: _pc(theme.sun),
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Merci d\'avoir été là pour ${event.name}.',
                    style: pw.TextStyle(
                      font: manrope,
                      fontSize: 11,
                      color: cream,
                    ),
                  ),
                ],
              ),
            ),
          );
          return widgets;
        },
      ),
    );

    return doc.save();
  }
}

pw.Widget _coverStat(
  String label,
  String value,
  PdfColor cream,
  PdfColor sun,
  pw.Font valueFont,
  pw.Font labelFont,
) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(
        value,
        style: pw.TextStyle(font: valueFont, fontSize: 18, color: sun),
      ),
      pw.SizedBox(height: 2),
      pw.Text(
        label,
        style: pw.TextStyle(font: labelFont, fontSize: 8, color: cream),
      ),
    ],
  );
}

class _Stats {
  _Stats({
    required this.total,
    required this.voices,
    required this.favorites,
    required this.totalAudio,
  });

  final int total;
  final int voices;
  final int favorites;
  final int totalAudio;

  factory _Stats.from(List<GuestMessage> messages) {
    return _Stats(
      total: messages.length,
      voices: messages.where((m) => m.isVoice).length,
      favorites: messages.where((m) => m.favorite).length,
      totalAudio: messages.fold<int>(
        0,
        (sum, m) => sum + (m.isVoice ? m.audioDurationMs : 0),
      ),
    );
  }
}

PdfColor _pc(Color c) => PdfColor.fromInt(c.toARGB32());

/// Peint le fond « nuit de fête » de la couverture : dégradé simulé par
/// bandes, confettis, guirlande de fanions et halo lumineux.
void _paintCover(PdfGraphics canvas, PdfPoint size, {required AppTheme theme}) {
  final w = size.x;
  final h = size.y;

  // Fond en bandes douces (pdf ne gère pas les dégradés nativement).
  const bands = 48;
  final top = _pc(theme.bgTop);
  final bottom = _pc(theme.bgBottom);
  for (var i = 0; i < bands; i++) {
    final t = i / (bands - 1);
    final color = PdfColor(
      top.red + (bottom.red - top.red) * t,
      top.green + (bottom.green - top.green) * t,
      top.blue + (bottom.blue - top.blue) * t,
    );
    canvas
      ..setFillColor(color)
      ..drawRect(0, h * i / bands, w, h / bands + 0.6)
      ..fillPath();
  }

  // Confettis.
  final dots = <List<double>>[
    [w * 0.84, h * 0.66, 11],
    [w * 0.9, h * 0.54, 6],
    [w * 0.78, h * 0.39, 7],
    [w * 0.1, h * 0.68, 8],
    [w * 0.18, h * 0.52, 5],
    [w * 0.88, h * 0.22, 9],
    [w * 0.08, h * 0.3, 6],
  ];
  final dotColors = [theme.accent, theme.sun, theme.pop1, theme.pop2, theme.pop3];
  for (var i = 0; i < dots.length; i++) {
    canvas
      ..setFillColor(_pc(dotColors[i % dotColors.length]))
      ..drawEllipse(dots[i][0], dots[i][1], dots[i][2], dots[i][2])
      ..fillPath();
  }

  // Guirlande de fanions en haut.
  final colors = [theme.accent, theme.sun, theme.pop1, theme.pop2, theme.pop3];
  const flagW = 40.0;
  const gap = 15.0;
  final count = ((w - 30) / (flagW + gap)).floor();
  final startX = (w - (count * flagW + (count - 1) * gap)) / 2;
  for (var i = 0; i < count; i++) {
    final x = startX + i * (flagW + gap);
    final topY = h - 16 - (i.isEven ? 0 : 6);
    canvas
      ..setFillColor(_pc(colors[i % colors.length]))
      ..moveTo(x, topY)
      ..lineTo(x + flagW, topY)
      ..lineTo(x + flagW / 2, topY - 40)
      ..closePath()
      ..fillPath();
  }

  // Discret disque solaire en bas à droite (couleur fondue opaque).
  final disc = Color.lerp(theme.bgBottom, theme.sun, 0.10)!;
  canvas
    ..setFillColor(_pc(disc))
    ..drawEllipse(w + 20, -30, 190, 190)
    ..fillPath();
}
