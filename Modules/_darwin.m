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

/* Mach counts are natural_t words, not bytes. Request only the
 * revision needed by the caller; newer SDKs can add more fields. */
static int
darwin_query_vm_info(task_vm_info_data_t *info,
                     mach_msg_type_number_t *count)
{
    mach_msg_type_number_t requested = *count;
    kern_return_t result = task_info(mach_task_self(), TASK_VM_INFO,
                                     (task_info_t)info, count);
    if (result != KERN_SUCCESS) {
        PyErr_Format(PyExc_RuntimeError,
                     "task_info(TASK_VM_INFO) failed: %d", (int)result);
        return -1;
    }
    if (*count < TASK_VM_INFO_REV1_COUNT || *count > requested) {
        PyErr_Format(PyExc_RuntimeError,
                     "task_info(TASK_VM_INFO) returned unexpected count "
                     "%u (requested %u, minimum %u)",
                     (unsigned int)*count, (unsigned int)requested,
                     (unsigned int)TASK_VM_INFO_REV1_COUNT);
        return -1;
    }
    return 0;
}

static PyObject *
darwin_memory_info(PyObject *Py_UNUSED(module), PyObject *Py_UNUSED(ignored))
{
    task_vm_info_data_t info = {0};
    mach_msg_type_number_t count = TASK_VM_INFO_REV1_COUNT;
    if (darwin_query_vm_info(&info, &count) < 0) {
        return NULL;
    }
    return Py_BuildValue("(KK)",
                         (unsigned long long)info.resident_size,
                         (unsigned long long)info.phys_footprint);
}

PyDoc_STRVAR(vm_info_doc,
"vm_info() -> dict\n"
"\n"
"Return a snapshot of the current process's Darwin VM accounting.\n"
"Memory sizes are bytes; region_count is a count. Physical footprint\n"
"peak is None when the SDK or kernel does not provide it.\n"
"Fields can overlap and must not be added to calculate total memory.\n"
"Does not include child processes.");

static PyObject *
darwin_vm_info(PyObject *Py_UNUSED(module), PyObject *Py_UNUSED(ignored))
{
    task_vm_info_data_t info = {0};
#ifdef TASK_VM_INFO_REV3_COUNT
    mach_msg_type_number_t count = TASK_VM_INFO_REV3_COUNT;
#else
    mach_msg_type_number_t count = TASK_VM_INFO_REV1_COUNT;
#endif
    if (darwin_query_vm_info(&info, &count) < 0) {
        return NULL;
    }

    PyObject *peak = Py_None;
#ifdef TASK_VM_INFO_REV3_COUNT
    if (count >= TASK_VM_INFO_REV3_COUNT &&
        info.ledger_phys_footprint_peak >= 0) {
        peak = PyLong_FromLongLong(info.ledger_phys_footprint_peak);
        if (peak == NULL) {
            return NULL;
        }
    }
#endif
    PyObject *snapshot = Py_BuildValue(
        "{s:K,s:K,s:K,s:K,s:K,s:K,s:K,s:K,s:K,s:K,s:O}",
        "resident_bytes", (unsigned long long)info.resident_size,
        "resident_peak_bytes", (unsigned long long)info.resident_size_peak,
        "physical_footprint_bytes", (unsigned long long)info.phys_footprint,
        "virtual_bytes", (unsigned long long)info.virtual_size,
        "internal_bytes", (unsigned long long)info.internal,
        "external_bytes", (unsigned long long)info.external,
        "compressed_bytes", (unsigned long long)info.compressed,
        "reusable_bytes", (unsigned long long)info.reusable,
        "page_size_bytes", (unsigned long long)info.page_size,
        "region_count", (unsigned long long)info.region_count,
        "physical_footprint_peak_bytes", peak);
    if (peak != Py_None) {
        Py_DECREF(peak);
    }
    return snapshot;
}

static PyMethodDef darwin_methods[] = {
    {"process_info", darwin_process_info, METH_NOARGS, process_info_doc},
    {"memory_info", darwin_memory_info, METH_NOARGS, memory_info_doc},
    {"vm_info", darwin_vm_info, METH_NOARGS, vm_info_doc},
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
