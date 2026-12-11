# ============================================
# FILE: constants.py
# FOLDER: app/lectures
#
# PURPOSE:
# Defines shared lecture and assessment storage settings.
#
# INPUT:
# None.
#
# PROCESS:
# Step 1: Define buckets, size limits, allowed extensions, and MIME types.
#
# OUTPUT:
# Values shared by upload, download, and text extraction functions.
# ============================================

lecture_bucket = "lectures"
assessment_bucket = "assessments"
submission_bucket = "submissions"

maximum_pdf_bytes = 10 * 1024 * 1024
maximum_upload_bytes = 10 * 1024 * 1024
signed_url_seconds = 3600

programming_file_extensions = [
    "py",
    "cpp",
    "cc",
    "cxx",
    "c",
    "h",
    "hpp",
    "java",
    "dart",
    "js",
    "jsx",
    "ts",
    "tsx",
    "html",
    "css",
    "sql",
    "json",
    "xml",
    "yaml",
    "yml",
    "php",
    "cs",
    "go",
    "rs",
    "kt",
    "kts",
    "swift",
    "rb",
    "pl",
    "sh",
    "bat",
    "ps1",
    "r",
    "m",
    "lua",
    "asm",
    "ipynb",
]

allowed_file_extensions = [
    "pdf",
    "doc",
    "docx",
    "ppt",
    "pptx",
    "xls",
    "xlsx",
    "txt",
    "csv",
    "md",
    "rtf",
    "zip",
    "rar",
    "7z",
    "tar",
    "gz",
    "pkt",
    "pka",
    "png",
    "jpg",
    "jpeg",
    "webp",
    "gif",
    "svg",
] + programming_file_extensions

extractable_file_extensions = [
    "pdf",
    "docx",
    "pptx",
    "txt",
    "csv",
    "md",
] + programming_file_extensions

allowed_mime_types = [
    "application/pdf",
    "application/msword",
    "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    "application/vnd.ms-powerpoint",
    "application/vnd.openxmlformats-officedocument.presentationml.presentation",
    "application/vnd.ms-excel",
    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    "application/rtf",
    "text/plain",
    "text/csv",
    "text/markdown",
    "application/zip",
    "application/x-zip-compressed",
    "application/x-rar-compressed",
    "application/vnd.rar",
    "application/x-7z-compressed",
    "application/x-tar",
    "application/gzip",
    "application/octet-stream",
    "image/png",
    "image/jpeg",
    "image/webp",
    "image/gif",
    "image/svg+xml",
]

mime_type_by_extension = {
    "pdf": "application/pdf",
    "doc": "application/msword",
    "docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
    "ppt": "application/vnd.ms-powerpoint",
    "pptx": "application/vnd.openxmlformats-officedocument.presentationml.presentation",
    "xls": "application/vnd.ms-excel",
    "xlsx": "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    "txt": "text/plain",
    "csv": "text/csv",
    "md": "text/markdown",
    "rtf": "application/rtf",
    "zip": "application/zip",
    "rar": "application/vnd.rar",
    "7z": "application/x-7z-compressed",
    "tar": "application/x-tar",
    "gz": "application/gzip",
    "pkt": "application/octet-stream",
    "pka": "application/octet-stream",
    "png": "image/png",
    "jpg": "image/jpeg",
    "jpeg": "image/jpeg",
    "webp": "image/webp",
    "gif": "image/gif",
    "svg": "image/svg+xml",
    "py": "text/x-python",
    "cpp": "text/x-c",
    "cc": "text/x-c",
    "cxx": "text/x-c",
    "c": "text/x-c",
    "h": "text/x-c",
    "hpp": "text/x-c",
    "java": "text/x-java-source",
    "dart": "text/plain",
    "js": "text/javascript",
    "jsx": "text/jsx",
    "ts": "text/typescript",
    "tsx": "text/tsx",
    "html": "text/html",
    "css": "text/css",
    "sql": "application/sql",
    "json": "application/json",
    "xml": "application/xml",
    "yaml": "application/x-yaml",
    "yml": "application/x-yaml",
    "php": "application/x-httpd-php",
    "cs": "text/plain",
    "go": "text/plain",
    "rs": "text/plain",
    "kt": "text/plain",
    "kts": "text/plain",
    "swift": "text/plain",
    "rb": "text/plain",
    "pl": "text/plain",
    "sh": "application/x-sh",
    "bat": "application/x-msdownload",
    "ps1": "application/x-powershell",
    "r": "text/plain",
    "m": "text/plain",
    "lua": "text/plain",
    "asm": "text/plain",
    "ipynb": "application/json",
}
