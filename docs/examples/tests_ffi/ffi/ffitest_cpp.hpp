// ffitest_cpp.hpp - C++ constructs. Only the extern "C" function can be bound by name.
#pragma once
extern "C" int ft_c_in_cpp(int a);          // bindable
int ft_plain_cpp_func(int a);               // C++ linkage -> must be skipped
namespace ft {
    int mangled_add(int a, int b);          // C++ linkage -> must be skipped
    struct Widget { int x; virtual void f(); int y; };   // vtable -> byte blob
}
class ClassWithMethods { public: int v; int get() const; static int make(); };  // methods never bound
