import 'package:flutter/material.dart';

class FileTypeHelper {
  const FileTypeHelper._();

  static const List<String> imageExtensions = <String>[
    'png',
    'jpg',
    'jpeg',
    'webp',
    'gif',
    'svg',
  ];

  static const List<String> archiveExtensions = <String>[
    'zip',
    'rar',
    '7z',
    'tar',
    'gz',
  ];

  static const List<String> packetExtensions = <String>['pkt', 'pka'];

  static const List<String> codeExtensions = <String>[
    'py',
    'cpp',
    'cc',
    'cxx',
    'c',
    'h',
    'hpp',
    'java',
    'dart',
    'js',
    'jsx',
    'ts',
    'tsx',
    'html',
    'css',
    'sql',
    'json',
    'xml',
    'yaml',
    'yml',
    'php',
    'cs',
    'go',
    'rs',
    'kt',
    'kts',
    'swift',
    'rb',
    'pl',
    'sh',
    'bat',
    'ps1',
    'r',
    'm',
    'lua',
    'asm',
    'ipynb',
  ];

  static const List<String> allowedExtensions = <String>[
    'pdf',
    'doc',
    'docx',
    'ppt',
    'pptx',
    'xls',
    'xlsx',
    'txt',
    'csv',
    'md',
    'rtf',
    'zip',
    'rar',
    '7z',
    'tar',
    'gz',
    'pkt',
    'pka',
    'png',
    'jpg',
    'jpeg',
    'webp',
    'gif',
    'svg',
    ...codeExtensions,
  ];

  static String normalize(String? fileType, String? fileName) {
    final String cleaned = (fileType ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('.', '');
    if (cleaned.isNotEmpty) {
      return cleaned;
    }

    final String name = (fileName ?? '').trim();
    final int dotIndex = name.lastIndexOf('.');
    if (dotIndex >= 0 && dotIndex < name.length - 1) {
      return name.substring(dotIndex + 1).toLowerCase();
    }

    return '';
  }

  static String badgeFor(String? fileType, [String? fileName]) {
    final String type = normalize(fileType, fileName);
    if (type.isEmpty) {
      return 'FILE';
    }
    if (type == 'jpg' || type == 'jpeg' || type == 'png') {
      return 'IMG';
    }
    if (type == 'doc' || type == 'docx') {
      return 'DOC';
    }
    if (type == 'ppt' || type == 'pptx') {
      return 'PPT';
    }
    if (type == 'xls' || type == 'xlsx') {
      return 'XLS';
    }
    return type.toUpperCase();
  }

  static IconData iconFor(String? fileType, [String? fileName]) {
    final String type = normalize(fileType, fileName);
    if (type == 'pdf') {
      return Icons.picture_as_pdf_rounded;
    }
    if (imageExtensions.contains(type)) {
      return Icons.image_rounded;
    }
    if (archiveExtensions.contains(type)) {
      return Icons.folder_zip_rounded;
    }
    if (type == 'xls' || type == 'xlsx' || type == 'csv') {
      return Icons.table_chart_rounded;
    }
    if (type == 'ppt' || type == 'pptx') {
      return Icons.slideshow_rounded;
    }
    if (type == 'doc' ||
        type == 'docx' ||
        type == 'txt' ||
        type == 'md' ||
        type == 'rtf') {
      return Icons.description_rounded;
    }
    if (codeExtensions.contains(type)) {
      return Icons.code_rounded;
    }
    if (packetExtensions.contains(type)) {
      return Icons.router_rounded;
    }
    return Icons.insert_drive_file_rounded;
  }

  static bool canExtractText(String? fileType, [String? fileName]) {
    final String type = normalize(fileType, fileName);
    if (type == 'pdf' || type == 'docx' || type == 'pptx') {
      return true;
    }
    if (type == 'txt' || type == 'csv' || type == 'md') {
      return true;
    }
    return codeExtensions.contains(type);
  }

  static String mimeTypeFor(String fileName) {
    final String type = normalize(null, fileName);
    if (type == 'pdf') {
      return 'application/pdf';
    }
    if (type == 'doc') {
      return 'application/msword';
    }
    if (type == 'docx') {
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    }
    if (type == 'ppt') {
      return 'application/vnd.ms-powerpoint';
    }
    if (type == 'pptx') {
      return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
    }
    if (type == 'xls') {
      return 'application/vnd.ms-excel';
    }
    if (type == 'xlsx') {
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    }
    if (type == 'txt') {
      return 'text/plain';
    }
    if (type == 'csv') {
      return 'text/csv';
    }
    if (type == 'md') {
      return 'text/markdown';
    }
    if (type == 'rtf') {
      return 'application/rtf';
    }
    if (type == 'zip') {
      return 'application/zip';
    }
    if (type == 'rar') {
      return 'application/vnd.rar';
    }
    if (type == '7z') {
      return 'application/x-7z-compressed';
    }
    if (type == 'tar') {
      return 'application/x-tar';
    }
    if (type == 'gz') {
      return 'application/gzip';
    }
    if (type == 'pkt' || type == 'pka') {
      return 'application/octet-stream';
    }
    if (type == 'png') {
      return 'image/png';
    }
    if (type == 'jpg' || type == 'jpeg') {
      return 'image/jpeg';
    }
    if (type == 'webp') {
      return 'image/webp';
    }
    if (type == 'gif') {
      return 'image/gif';
    }
    if (type == 'svg') {
      return 'image/svg+xml';
    }
    if (type == 'html') {
      return 'text/html';
    }
    if (type == 'css') {
      return 'text/css';
    }
    if (type == 'json') {
      return 'application/json';
    }
    if (type == 'xml') {
      return 'application/xml';
    }
    return 'application/octet-stream';
  }

  static MediaTypeParts? splitMimeType(String mimeType) {
    final List<String> parts = mimeType.split('/');
    if (parts.length != 2) {
      return null;
    }
    if (parts[0].trim().isEmpty || parts[1].trim().isEmpty) {
      return null;
    }
    return MediaTypeParts(parts[0].trim(), parts[1].trim());
  }
}

class MediaTypeParts {
  const MediaTypeParts(this.type, this.subtype);

  final String type;
  final String subtype;
}
