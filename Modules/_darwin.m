/* Native macOS Foundation process information. */
#include "Python.h"
#import <Foundation/Foundation.h>
#include <mach/mach.h>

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

PyDoc_STRVAR(memory_info_doc,
"memory_info() -> (resident_bytes, physical_footprint_bytes)\n"
"\n"
"Return the current process's resident memory and physical footprint in bytes.\n"
"Does not include child processes.");

static PyObject *
darwin_memory_info(PyObject *Py_UNUSED(module), PyObject *Py_UNUSED(ignored))
{
    task_vm_info_data_t info = {0};
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    kern_return_t result = task_info(mach_task_self(), TASK_VM_INFO,
                                     (task_info_t)&info, &count);
    if (result != KERN_SUCCESS || count < TASK_VM_INFO_REV1_COUNT) {
        PyErr_Format(PyExc_RuntimeError,
                     "task_info(TASK_VM_INFO) failed: %d (count %u)",
                     (int)result, (unsigned int)count);
        return NULL;
    }
    return Py_BuildValue("(KK)",
                         (unsigned long long)info.resident_size,
                         (unsigned long long)info.phys_footprint);
}

static PyMethodDef darwin_methods[] = {
    {"process_info", darwin_process_info, METH_NOARGS, process_info_doc},
    {"memory_info", darwin_memory_info, METH_NOARGS, memory_info_doc},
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
