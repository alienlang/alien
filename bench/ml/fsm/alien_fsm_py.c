// bench/alien_fsm_py.c
// Razor-thin CPython METH_FASTCALL wrapper (zero logic; forwards directly to Pure-Alien alien_fsm.o)
// for apples-to-apples Python-call-boundary benchmarking against xgrammar (TVM-FFI) & llguidance (PyO3).

#define PY_SSIZE_T_CLEAN
#include <Python.h>
#include <stdint.h>
#include "../../../ext/ml/fsm/build/alien_fsm.h"

static PyObject* py_fill_bitmask(PyObject* self, PyObject* const* args, Py_ssize_t nargs) {
    (void)self;
    if (nargs != 3) { PyErr_SetString(PyExc_TypeError, "expected 3 args"); return NULL; }
    void* m = (void*)(uintptr_t)PyLong_AsUnsignedLongLong(args[0]);
    void* out = (void*)(uintptr_t)PyLong_AsUnsignedLongLong(args[1]);
    int32_t w = (int32_t)PyLong_AsLong(args[2]);
    return PyLong_FromLong(alien_fsm_fill_bitmask(m, out, w));
}

static PyObject* py_accept_token(PyObject* self, PyObject* const* args, Py_ssize_t nargs) {
    (void)self;
    if (nargs != 2) { PyErr_SetString(PyExc_TypeError, "expected 2 args"); return NULL; }
    void* m = (void*)(uintptr_t)PyLong_AsUnsignedLongLong(args[0]);
    int32_t tok = (int32_t)PyLong_AsLong(args[1]);
    return PyLong_FromLong(alien_fsm_accept_token(m, tok));
}

static PyObject* py_rollback(PyObject* self, PyObject* const* args, Py_ssize_t nargs) {
    (void)self;
    if (nargs != 2) { PyErr_SetString(PyExc_TypeError, "expected 2 args"); return NULL; }
    void* m = (void*)(uintptr_t)PyLong_AsUnsignedLongLong(args[0]);
    int32_t k = (int32_t)PyLong_AsLong(args[1]);
    return PyLong_FromLong(alien_fsm_rollback(m, k));
}

static PyObject* py_init(PyObject* self, PyObject* Py_UNUSED(ignored)) {
    (void)self;
    return PyLong_FromLong(alien_lib_init());
}

static PyMethodDef Methods[] = {
    {"init", py_init, METH_NOARGS, "Init Alien runtime"},
    {"fill_bitmask", (PyCFunction)py_fill_bitmask, METH_FASTCALL, "Fill u64 bitmask"},
    {"accept_token", (PyCFunction)py_accept_token, METH_FASTCALL, "Accept token"},
    {"rollback", (PyCFunction)py_rollback, METH_FASTCALL, "Rollback k tokens"},
    {NULL, NULL, 0, NULL}
};

static struct PyModuleDef moduledef = {
    PyModuleDef_HEAD_INIT, "_alien_fsm_py", NULL, -1, Methods
};

PyMODINIT_FUNC PyInit__alien_fsm_py(void) {
    return PyModule_Create(&moduledef);
}
