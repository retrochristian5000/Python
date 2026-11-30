/* Native macOS Foundation process information. */
#include "Python.h"
#import <Foundation/Foundation.h>

PyDoc_STRVAR(process_info_doc,
"process_info() -> (version, processor_counts, physical_memory)\n"
"\n"
"Return native macOS product version, advertised and active CPU counts,\n"
"and physical memory in bytes. Do not call after fork without exec.");

static PyObject *
darwin_process_info(PyObject *Py_UNUSED(module), PyObject *Py_UNUSED(ignored))
{
    @autoreleasepool {
        NSProcessInfo *info = [NSProcessInfo processInfo];
        NSOperatingSystemVersion version = info.operatingSystemVersion;
        return Py_BuildValue("((LLL)(KK)K)",
                             (long long)version.majorVersion,
                             (long long)version.minorVersion,
                             (long long)version.patchVersion,
                             (unsigned long long)info.processorCount,
                             (unsigned long long)info.activeProcessorCount,
                             (unsigned long long)info.physicalMemory);
    }
}

static PyMethodDef darwin_methods[] = {
    {"process_info", darwin_process_info, METH_NOARGS, process_info_doc},
    {NULL, NULL, 0, NULL}
};

static PyModuleDef_Slot darwin_slots[] = {
    {Py_mod_multiple_interpreters, Py_MOD_PER_INTERPRETER_GIL_SUPPORTED},
    {Py_mod_gil, Py_MOD_GIL_NOT_USED},
    {0, NULL}
};

static struct PyModuleDef darwin_module = {
    PyModuleDef_HEAD_INIT,
    .m_name = "_darwin",
    .m_doc = "Private macOS Foundation process information.",
    .m_size = 0,
    .m_methods = darwin_methods,
    .m_slots = darwin_slots,
};

PyMODINIT_FUNC
PyInit__darwin(void)
{
    return PyModuleDef_Init(&darwin_module);
}
