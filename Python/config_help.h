#ifndef Py_CONFIG_HELP_H
#define Py_CONFIG_HELP_H

// Internal command-line help; used before interpreter initialization.
void _PyConfig_PrintUsage(int error, const wchar_t *program);
void _PyConfig_PrintEnvvarsUsage(void);
void _PyConfig_PrintXOptionsUsage(void);
void _PyConfig_PrintCompleteUsage(const wchar_t *program);

#endif
