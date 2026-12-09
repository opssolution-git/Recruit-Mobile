import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

// Generated from the website's SkillLogo.tsx (recruitment/client/src/components/recruit),
// so a skill shows the same mark in the app as on the site.

/// The logo of a known developer skill (React, Docker, Java, ...), or [fallback].
class SkillLogo extends StatelessWidget {
  const SkillLogo(this.skill, {super.key, this.size = 16, this.fallback = const SizedBox.shrink()});
  final String skill;
  final double size;
  final Widget fallback;

  /// Whether [skill] has a logo.
  static bool has(String skill) => _key(skill) != null;

  static String? _key(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'c++' || lower == 'c ++') return 'cpp';
    if (lower == 'c#' || lower == 'c #') return 'csharp';
    if (lower == '.net' || lower == 'dot net') return 'dotnet';
    return _aliases[lower.replaceAll(RegExp(r'[\s._-]+'), '')];
  }

  @override
  Widget build(BuildContext context) {
    final k = _key(skill);
    if (k == null) return fallback;
    final svg = _svgs[k];
    if (svg != null) return SvgPicture.string(svg, width: size, height: size);
    final b = _badges[k]!;
    final scale = size / 24;
    final fs =
        (b.$3.length >= 4
            ? 7.4
            : b.$3.length == 3
            ? 8.8
            : b.$3.length == 2
            ? 10.5
            : 12.5) *
        scale;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Color(b.$1), borderRadius: BorderRadius.circular(b.$4 * scale)),
      child: Text(
        b.$3,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
        style: TextStyle(color: Color(b.$2), fontSize: fs, fontWeight: FontWeight.w800, height: 1, letterSpacing: -0.2 * scale),
      ),
    );
  }
}

/// Background, text colour, label, corner radius (on a 24 px square).
const Map<String, (int, int, String, double)> _badges = {
  'typescript': (0xFF3178C6, 0xFFFFFFFF, 'TS', 4),
  'php': (0xFF777BB4, 0xFFFFFFFF, 'php', 12),
  'express': (0xFF111827, 0xFFFFFFFF, 'ex', 12),
  'node': (0xFF339933, 0xFFFFFFFF, 'JS', 6),
  'nextjs': (0xFF0F172A, 0xFFFFFFFF, 'N', 12),
  'nestjs': (0xFFE0234E, 0xFFFFFFFF, 'Ns', 6),
  'svelte': (0xFFFF3E00, 0xFFFFFFFF, 'S', 6),
  'bootstrap': (0xFF7952B3, 0xFFFFFFFF, 'B', 6),
  'sass': (0xFFCC6699, 0xFFFFFFFF, 'Sass', 5),
  'java': (0xFFEA2D2E, 0xFFFFFFFF, 'Java', 5),
  'c': (0xFF00599C, 0xFFFFFFFF, 'C', 12),
  'cpp': (0xFF00599C, 0xFFFFFFFF, 'C++', 5),
  'csharp': (0xFF512BD4, 0xFFFFFFFF, 'C#', 5),
  'dotnet': (0xFF512BD4, 0xFFFFFFFF, '.NET', 5),
  'go': (0xFF00ADD8, 0xFFFFFFFF, 'Go', 5),
  'rust': (0xFF181717, 0xFFFFFFFF, 'Rs', 12),
  'swift': (0xFFF05138, 0xFFFFFFFF, 'Sw', 5),
  'dart': (0xFF0175C2, 0xFFFFFFFF, 'Dart', 5),
  'sql': (0xFF0284C7, 0xFFFFFFFF, 'SQL', 5),
  'mysql': (0xFF00758F, 0xFFFFFFFF, 'MyS', 5),
  'postgres': (0xFF336791, 0xFFFFFFFF, 'PG', 5),
  'redis': (0xFFDC382D, 0xFFFFFFFF, 'Rd', 5),
  'graphql': (0xFFE10098, 0xFFFFFFFF, 'GQL', 12),
  'github': (0xFF181717, 0xFFFFFFFF, 'GH', 12),
  'gitlab': (0xFFFC6D26, 0xFFFFFFFF, 'GL', 5),
  'docker': (0xFF2496ED, 0xFFFFFFFF, 'Dk', 5),
  'kubernetes': (0xFF326CE5, 0xFFFFFFFF, 'K8s', 12),
  'aws': (0xFF232F3E, 0xFFFF9900, 'AWS', 5),
  'gcp': (0xFF4285F4, 0xFFFFFFFF, 'GCP', 5),
  'azure': (0xFF0078D4, 0xFFFFFFFF, 'Az', 5),
  'firebase': (0xFFFFCA28, 0xFF1E293B, 'FB', 5),
  'supabase': (0xFF3ECF8E, 0xFF0F172A, 'SB', 5),
  'linux': (0xFF1E293B, 0xFFFACC15, '>_', 5),
  'nginx': (0xFF009639, 0xFFFFFFFF, 'Ng', 5),
  'redux': (0xFF764ABC, 0xFFFFFFFF, 'Rx', 12),
  'vite': (0xFF646CFF, 0xFFFFD62E, 'V', 5),
  'jquery': (0xFF0769AD, 0xFFFFFFFF, 'jQ', 5),
  'nuxt': (0xFF00DC82, 0xFF0F172A, 'Nx', 5),
  'django': (0xFF092E20, 0xFFFFFFFF, 'dj', 5),
  'flask': (0xFF1E293B, 0xFFFFFFFF, 'Fl', 5),
  'spring': (0xFF6DB33F, 0xFFFFFFFF, 'Sp', 12),
  'prisma': (0xFF2D3748, 0xFFFFFFFF, 'Pr', 5),
  'postman': (0xFFFF6C37, 0xFFFFFFFF, 'PM', 12),
};

const Map<String, String> _svgs = {
  'html': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <path fill="#E34F26" d="M3 2l1.6 18.2L12 22l7.4-1.8L21 2H3z" /> <path fill="#EF652A" d="M12 3.5v17l5.9-1.5 1.4-15.5H12z" /> <path fill="#FFFFFF" d="M6.8 6.4h10.4l-.2 2.2H9.3l.2 2.2h7.3l-.6 6.1L12 18.1l-4.2-1.2-.3-3.1h2.2l.2 1.5 2.1.6 2.1-.6.3-2.5H7.5l-.7-6.4z" /> </svg>',
  'css': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <path fill="#1572B6" d="M3 2l1.6 18.2L12 22l7.4-1.8L21 2H3z" /> <path fill="#33A9DC" d="M12 3.5v17l5.9-1.5 1.4-15.5H12z" /> <path fill="#FFFFFF" d="M6.9 6.4h10.2l-.3 2.2H9.6l.2 2.2h6.8l-.6 6.1-4 1.2-4-1.2-.3-3.1h2.2l.2 1.5 1.9.5 1.9-.5.3-2.5H7.7l-.8-6.4z" /> </svg>',
  'javascript': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <rect width="24" height="24" rx="4" fill="#F7DF1E" /> <path fill="#1E293B" d="M10.4 17.9c0 1.7-1 2.6-2.5 2.6-1.1 0-1.9-.5-2.3-1.3l1.4-.9c.3.5.5.8 1 .8s.8-.3.8-1V11h1.6v6.9zm3.2-.2c.5.7 1.1 1.2 2.1 1.2.9 0 1.4-.4 1.4-1s-.5-.9-1.6-1.4l-.6-.3c-1.6-.7-2.7-1.6-2.7-3.4 0-1.7 1.3-3 3.3-3 1.4 0 2.5.5 3.2 1.8l-1.4.9c-.4-.6-.8-.9-1.8-.9-.8 0-1.3.4-1.3.9s.5.9 1.6 1.3l.6.3c1.9.8 3 1.6 3 3.5 0 2-1.6 3.1-3.7 3.1-2.1 0-3.4-1-4.1-2.3l1.6-1z" /> </svg>',
  'react': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <circle cx="12" cy="12" r="2.1" fill="#087EA4" /> <g fill="none" stroke="#087EA4" stroke-width="1.35"> <ellipse cx="12" cy="12" rx="10" ry="3.8" /> <ellipse cx="12" cy="12" rx="10" ry="3.8" transform="rotate(60 12 12)" /> <ellipse cx="12" cy="12" rx="10" ry="3.8" transform="rotate(120 12 12)" /> </g> </svg>',
  'vue': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <path fill="#41B883" d="M2 3.5h4.2L12 13.5 17.8 3.5H22L12 20.8 2 3.5z" /> <path fill="#35495E" d="M6.2 3.5h3.5L12 7.6l2.3-4.1h3.5L12 13.5 6.2 3.5z" /> </svg>',
  'laravel': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <path fill="none" stroke="#FF2D20" stroke-width="1.65" stroke-linejoin="round" d="M3.5 5.2l3.8-1.9 3.8 1.9v7l5.6-2.9 3.8 1.9v4.6l-7.5 4.3-9.5-5V5.2zm0 0l3.8 1.9v7.9M7.3 7.1l3.8-1.9m0 7l-3.8 2.1m5.7 5.8v-4.6l7.5-4.3m-3.7-1.9l-3.8 2.1v4.2" /> </svg>',
  'angular': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <path fill="#DD0031" d="M12 2L3 5.2l1.4 11.7L12 22l7.6-5.1L21 5.2 12 2z" /> <path fill="#FFFFFF" d="M12 5.4L7.2 16.5h1.8l1-2.4h4l1 2.4h1.8L12 5.4zm1.3 6.9h-2.6L12 9.1l1.3 3.2z" /> </svg>',
  'tailwind': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <path fill="#06B6D4" d="M12 5.5c-2.7 0-4.4 1.3-5.1 4 1-1.3 2.2-1.8 3.6-1.5.8.2 1.3.7 1.9 1.3 1 1 2.1 2.2 4.6 2.2 2.7 0 4.4-1.3 5.1-4-1 1.3-2.2 1.8-3.6 1.5-.8-.2-1.3-.7-1.9-1.3-1-1-2.1-2.2-4.6-2.2zm-5 7c-2.7 0-4.4 1.3-5.1 4 1-1.3 2.2-1.8 3.6-1.5.8.2 1.3.7 1.9 1.3 1 1 2.1 2.2 4.6 2.2 2.7 0 4.4-1.3 5.1-4-1 1.3-2.2 1.8-3.6 1.5-.8-.2-1.3-.7-1.9-1.3-1-1-2.1-2.2-4.6-2.2z" /> </svg>',
  'python': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <path fill="#3776AB" d="M11.9 2.2c-4.7 0-4.4 2-4.4 2v2.1h4.5v.7H5.7s-3-.3-3 4.4 2.6 4.5 2.6 4.5h1.6v-2.2s-.1-2.6 2.5-2.6h4.4s2.4 0 2.4-2.3V4.6s.4-2.4-4.3-2.4zm-2.4 1.4a.8.8 0 1 1 0 1.6.8.8 0 0 1 0-1.6z" /> <path fill="#FFD43B" d="M12.1 21.8c4.7 0 4.4-2 4.4-2v-2.1H12V17h6.3s3 .3 3-4.4-2.6-4.5-2.6-4.5h-1.6v2.2s.1 2.6-2.5 2.6h-4.4s-2.4 0-2.4 2.3v4.2s-.4 2.4 4.3 2.4zm2.4-1.4a.8.8 0 1 1 0-1.6.8.8 0 0 1 0 1.6z" /> </svg>',
  'ruby': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <path fill="#CC342D" d="M5 4h14l3 5-10 12L2 9l3-5z" /> <path fill="#FFFFFF" fill-opacity="0.25" d="M5 4l3.5 5H2l3-5zm14 0l3 5h-6.5L19 4zM8.5 9h7L12 21 8.5 9z" /> </svg>',
  'kotlin': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <polygon fill="#7F52FF" points="3,3 21,3 12,12 21,21 3,21" /> <polygon fill="#C711E1" points="3,3 12,3 3,12" /> </svg>',
  'flutter': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <polygon fill="#54C5F8" points="14,2 4,12 7.1,15.1 20.2,2" /> <polygon fill="#02569B" points="14,11 8.7,16.3 14,21.6 20.2,21.6 14.9,16.3 20.2,11" /> </svg>',
  'mongodb': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <path fill="#47A248" d="M12 2.5C9.2 6.3 7.5 9.6 7.5 13c0 3.1 1.7 5.7 4 7.1v2.1h1v-2.1c2.3-1.4 4-4 4-7.1 0-3.4-1.7-6.7-4.5-10.5z" /> <path fill="#FFFFFF" fill-opacity="0.3" d="M12 2.5v17.6c2.3-1.4 4-4 4-7.1 0-3.4-1.7-6.7-4-10.5z" /> </svg>',
  'git': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <rect x="4" y="4" width="16" height="16" rx="3" transform="rotate(45 12 12)" fill="#F05032" /> <circle cx="12" cy="8.5" r="1.4" fill="#FFFFFF" /> <circle cx="12" cy="15.5" r="1.4" fill="#FFFFFF" /> <circle cx="15.2" cy="12" r="1.4" fill="#FFFFFF" /> <path d="M12 8.5v7M12 9.5l3.2 2.5" stroke="#FFFFFF" stroke-width="1.3" /> </svg>',
  'figma': '<svg xmlns="http://www.w3.org/2000/svg" view-box="0 0 24 24"> <rect width="24" height="24" rx="5" fill="#1E1E1E" /> <path fill="#F24E1E" d="M9.2 4.5H12v4.9H9.2a2.45 2.45 0 1 1 0-4.9z" /> <path fill="#FF7262" d="M12 4.5h2.8a2.45 2.45 0 1 1 0 4.9H12V4.5z" /> <path fill="#A259FF" d="M9.2 9.55H12v4.9H9.2a2.45 2.45 0 1 1 0-4.9z" /> <path fill="#1ABCFE" d="M14.8 9.55a2.45 2.45 0 1 1 0 4.9 2.45 2.45 0 0 1 0-4.9z" /> <path fill="#0ACF83" d="M9.2 14.6H12v2.45a2.45 2.45 0 1 1-2.8-2.45z" /> </svg>',
};

const Map<String, String> _aliases = {
  'html': 'html',
  'html5': 'html',
  'css': 'css',
  'css3': 'css',
  'javascript': 'javascript',
  'js': 'javascript',
  'ecmascript': 'javascript',
  'typescript': 'typescript',
  'ts': 'typescript',
  'react': 'react',
  'reactjs': 'react',
  'reactnative': 'react',
  'vue': 'vue',
  'vuejs': 'vue',
  'nuxt': 'nuxt',
  'nuxtjs': 'nuxt',
  'php': 'php',
  'laravel': 'laravel',
  'express': 'express',
  'expressjs': 'express',
  'node': 'node',
  'nodejs': 'node',
  'next': 'nextjs',
  'nextjs': 'nextjs',
  'nest': 'nestjs',
  'nestjs': 'nestjs',
  'angular': 'angular',
  'angularjs': 'angular',
  'svelte': 'svelte',
  'tailwind': 'tailwind',
  'tailwindcss': 'tailwind',
  'bootstrap': 'bootstrap',
  'sass': 'sass',
  'scss': 'sass',
  'python': 'python',
  'py': 'python',
  'java': 'java',
  'c': 'c',
  'cpp': 'cpp',
  'csharp': 'csharp',
  'dotnet': 'dotnet',
  'aspnet': 'dotnet',
  'aspdotnet': 'dotnet',
  'go': 'go',
  'golang': 'go',
  'rust': 'rust',
  'ruby': 'ruby',
  'rails': 'ruby',
  'rubyonrails': 'ruby',
  'kotlin': 'kotlin',
  'swift': 'swift',
  'dart': 'dart',
  'flutter': 'flutter',
  'sql': 'sql',
  'sqlite': 'sql',
  'mssql': 'sql',
  'mysql': 'mysql',
  'mariadb': 'mysql',
  'postgres': 'postgres',
  'postgresql': 'postgres',
  'mongodb': 'mongodb',
  'mongo': 'mongodb',
  'redis': 'redis',
  'graphql': 'graphql',
  'git': 'git',
  'github': 'github',
  'gitlab': 'gitlab',
  'docker': 'docker',
  'kubernetes': 'kubernetes',
  'k8s': 'kubernetes',
  'aws': 'aws',
  'amazonwebservices': 'aws',
  'gcp': 'gcp',
  'googlecloud': 'gcp',
  'azure': 'azure',
  'firebase': 'firebase',
  'supabase': 'supabase',
  'linux': 'linux',
  'bash': 'linux',
  'shell': 'linux',
  'nginx': 'nginx',
  'figma': 'figma',
  'redux': 'redux',
  'vite': 'vite',
  'jquery': 'jquery',
  'django': 'django',
  'flask': 'flask',
  'fastapi': 'python',
  'spring': 'spring',
  'springboot': 'spring',
  'prisma': 'prisma',
  'postman': 'postman',
};
