import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Hand-drawn illustrations from the Figma design, rendered from inline SVG.

/// Seaside village scene used as the trip cover.
class CoastIllustration extends StatelessWidget {
  const CoastIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(_coast, fit: BoxFit.cover, alignment: Alignment.bottomCenter);
  }
}

/// Smiling suitcase mascot.
class SuitcaseBuddy extends StatelessWidget {
  final double size;
  const SuitcaseBuddy({super.key, this.size = 92});

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(_suitcase, width: size, height: size);
  }
}

/// Flight path, plane, sun, cloud and star doodles for hero cards.
class TravelDoodles extends StatelessWidget {
  const TravelDoodles({super.key});

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(_doodles, fit: BoxFit.cover);
  }
}

const _coast = '''
<svg viewBox="0 0 430 230" xmlns="http://www.w3.org/2000/svg">
<rect width="430" height="230" fill="#BDEBFF"/>
<circle cx="342" cy="55" r="30" fill="#FFD166" stroke="#353149" stroke-width="3"/>
<path d="M0 130 72 73l62 46 62-77 70 80 65-54 99 79v83H0Z" fill="#9F8BE8"/>
<path d="m0 145 74-56 38 31 84-64 70 78 67-51 97 73v74H0Z" fill="#6FCBB1"/>
<path d="M0 146c70-19 110 32 180 15 79-18 131-1 250-15v84H0Z" fill="#4FA9DC"/>
<path d="M0 178c75-18 117 24 185 9 80-18 155 12 245-6v49H0Z" fill="#6EC7EA"/>
<g stroke="#353149" stroke-width="2">
<path d="M46 127h40v51H46z" fill="#FFF7E9"/><path d="m41 127 25-19 25 19" fill="#FF8068"/><path d="M58 143h11v12H58zm16 0h7v21h-7z" fill="#FFD166"/>
<path d="M104 118h43v54h-43z" fill="#FFE6F2"/><path d="m98 118 28-22 27 22" fill="#FFD166"/><path d="M115 134h10v12h-10zm18 0h8v22h-8z" fill="#8ED7FF"/>
<path d="M283 126h47v49h-47z" fill="#FFF7E9"/><path d="m278 126 29-23 29 23" fill="#FF8068"/><path d="M292 141h10v12h-10zm18 0h9v23h-9z" fill="#9F8BE8"/>
<path d="M350 119h38v54h-38z" fill="#FFF0C7"/><path d="m345 119 24-18 24 18" fill="#FF9ABF"/><path d="M360 135h9v11h-9zm15 0h7v22h-7z" fill="#6FCBB1"/>
</g>
<path d="M165 205c18-10 42-10 60 0" stroke="#FFFFFF" stroke-width="4" stroke-linecap="round" opacity=".8" fill="none"/>
<path d="m197 184 9 4-9 4 2-3h-8v-2h8l-2-3Z" fill="#FFD166" stroke="#353149"/>
<path d="M218 56c8-14 29-9 30 6 14-4 22 16 7 22h-39c-13-4-10-24 2-28Z" fill="#FFFFFF" stroke="#353149" stroke-width="2"/>
</svg>
''';

const _suitcase = '''
<svg viewBox="0 0 92 92" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M34 26v-7c0-6 5-10 12-10s12 4 12 10v7" stroke="#353149" stroke-width="5" stroke-linecap="round"/>
<rect x="15" y="25" width="62" height="54" rx="16" fill="#FF8A70" stroke="#353149" stroke-width="4"/>
<path d="M30 25v54m32-54v54" stroke="#353149" stroke-width="3" opacity=".35"/>
<circle cx="36" cy="48" r="3" fill="#353149"/><circle cx="56" cy="48" r="3" fill="#353149"/>
<path d="M36 60c6 6 14 6 20 0" stroke="#353149" stroke-width="3" stroke-linecap="round"/>
<path d="m21 39-9-6m68 6 8-7" stroke="#353149" stroke-width="4" stroke-linecap="round"/>
<circle cx="29" cy="82" r="5" fill="#FFD166" stroke="#353149" stroke-width="3"/><circle cx="64" cy="82" r="5" fill="#FFD166" stroke="#353149" stroke-width="3"/>
</svg>
''';

const _doodles = '''
<svg viewBox="0 0 390 235" fill="none" xmlns="http://www.w3.org/2000/svg">
<path d="M38 68c38-42 88-44 117-14 26 27 6 61 38 75 38 17 65-41 119-21" stroke="#FFFFFF" stroke-width="2" stroke-dasharray="5 8" opacity=".7"/>
<path d="m142 38 30 9-30 10 6-8-15-2 15-2-6-7Z" fill="#FFD166" stroke="#353149" stroke-width="2"/>
<path d="M28 166c12-14 22 14 34 0s22 14 34 0" stroke="#FFDA66" stroke-width="4" stroke-linecap="round"/>
<circle cx="327" cy="50" r="18" fill="#FF8068" fill-opacity=".67" stroke="#FFF3A6" stroke-width="3"/>
<path d="M327 20v-9m0 78v-9m30-30h9m-78 0h9m51-21 7-7m-55 55 7-7m41 0 7 7m-55-55 7 7" stroke="#FFF3A6" stroke-width="3" stroke-linecap="round"/>
<path d="M267 178c-12 0-14-18-2-22 2-18 29-20 35-4 15-3 22 21 5 26h-38Z" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round" opacity=".85"/>
<path d="M275 187h22" stroke="#FFFFFF" stroke-width="3" stroke-linecap="round" opacity=".85"/>
<path d="m82 30 4 9 10 2-8 7 2 10-8-5-9 5 2-10-7-7 10-2 4-9Z" fill="#BDF17A" stroke="#353149" stroke-width="2"/>
</svg>
''';
