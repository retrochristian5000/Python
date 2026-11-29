# Reference for Python physical source lines (LF, CRLF, and CR).
# Run with LC_ALL=C so UTF-8 source is preserved as bytes.
# A trailing CR is either part of CRLF or the last physical newline.
{
    sub(/\r$/, "")
    gsub(/\r/, "\n")
    printf "%s\n", $0
}
