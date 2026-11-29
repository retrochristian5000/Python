/* Independent RFC 8259 section 6 number grammar.
 * Input: one candidate numeric token per LF-terminated record.
 * Output: 1 for a complete number, 0 otherwise.
 * This test tool is not linked into the Python interpreter.
 */
%{
#include <stdio.h>

static int yylex(void);
static void yyerror(const char *message);
%}

%token NONZERO EXPONENT INVALID
%expect 0

%%
input:
    %empty
  | input number '\n' { if (puts("1") == EOF) YYABORT; }
  | input error '\n'  { if (puts("0") == EOF) YYABORT; yyerrok; }
  ;

number:
    minus integer fraction exponent
  ;

minus:
    %empty
  | '-'
  ;

integer:
    '0'
  | NONZERO digits_opt
  ;

digits_opt:
    %empty
  | digits
  ;

digits:
    digit
  | digits digit
  ;

digit:
    '0'
  | NONZERO
  ;

fraction:
    %empty
  | '.' digits
  ;

exponent:
    %empty
  | EXPONENT sign digits
  ;

sign:
    %empty
  | '+'
  | '-'
  ;
%%

static int
yylex(void)
{
    int ch = getchar();
    if (ch == EOF)
        return 0;
    if (ch >= '1' && ch <= '9')
        return NONZERO;
    if (ch == 'e' || ch == 'E')
        return EXPONENT;
    switch (ch) {
        case '0': case '-': case '+': case '.': case '\n':
            return ch;
        default:
            return INVALID;
    }
}

static void
yyerror(const char *message)
{
    /* Rejected candidates are expected; the recovery rule reports them. */
    (void)message;
}

int
main(void)
{
    int status = yyparse();
    if (ferror(stdin) || fflush(stdout) == EOF)
        return 1;
    return status;
}
