# OmniScript probe results

Engine: `.\bin\Release-windows-x86_64\Osengine.exe`  |  run: 2026-12-04T16:14:47
Version: `[0;37mOmniscript version 1.0.0[0m`

| Probe | Expected | Actual | Verdict |
|---|---|---|---|
| A01_u8_mul | A01=300 | A01=300 | MATCH |
| A02_u8_sub_neg | A02=-10 | A02=-10 | MATCH |
| A03_u8_plus_int_var | A03=300 | A03=300 | MATCH |
| A04_u16_mul | A04=120000 | A04=120000 | MATCH |
| C01_switch_charptr | C01=2 | C01=2 | MATCH |
| C02_enum_shift_value | ERROR | exit=1; syntax error: Enum values must be compile-time integers | MATCH |
| C03_enum_negative | ERROR | C03=0 | DIFFERENT |
| C04_private_field | C04=1 | exit=1; syntax error: 'private' is a reserved keyword and can't be used as a field name. Try renaming it (e.g. 'isPrivate'). | DIFFERENT |
| C05_const_field_assign | C05=2 | exit=1; syntax error: 'const' is a reserved keyword and can't be used as a field name. Try renaming it (e.g. 'constant'). | DIFFERENT |
| C06_inheritance | C06a=7,C06b=7 | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| C07_return_only_overload | ERROR | C07=2 | DIFFERENT |
| C08_constrained_infer | C08=11 | C08=11 | MATCH |
| C09_volatile_var | C09=8 | C09=8 | MATCH |
| C10_volatile_ptr | C10=9 | C10=9 | MATCH |
| C11_volatile_param | ERROR | exit=1; type error: 'volatile' is only supported on pointer types (e.g. `volatile u32*`); for a plain variable take its address and use a volatile p... | MATCH |
| C12_volatile_prefix_let | ERROR | C12=0 | DIFFERENT |
| C13a_intrinsic_semicolon | C13a=42 | C13a=42 | MATCH |
| C13b_intrinsic_braces | C13b=42 | C13b=42 | MATCH |
| C14_intrinsic_undeclared | ERROR | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | MATCH |
| C15_ir_volatile_var | IR | exit=0; IR lines=51 | DIFFERENT (missing: load volatile / store volatile) |
| C16_ir_volatile_ptr | IR | exit=0; IR lines=53 | DIFFERENT (missing: load volatile / store volatile) |
| C17_align_global | C17=0 | C17=0 | MATCH |
| C18_align_local | C18=0 | C18=0 | MATCH |
| C19a_align_zero | ERROR | exit=1; syntax error: Expected token type: RightParen, found 'IntegerLiteral' | MATCH |
| C19b_align_131072 | ERROR | exit=1; syntax error: align(N) needs a power of two between 1 and 65536 for variable 'G19b' (got '131072') | MATCH |
| C20_packed_generic | C20=5 | C20=5 | MATCH |
| C21_plain_generic_baseline | C21=8 | C21=8 | MATCH |
| C22_uncalled_not_compiled | C22=1 | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| C23_modfn_as_arg | C23a=8 | C23a=8 | MATCH |
| C23b_modfn_to_var | C23b=8 | C23b=8 | MATCH |
| C23c_modfn_wrapper | C23c=8 | C23c=8 | MATCH |
| C24_nested_capture | ERROR | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | MATCH |
| C25a_no_hoisting | ERROR | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | MATCH |
| C25b_prototype | NONE | C25b=1 | RECORD |
| E01_enum_neg_autoinc | E01=-4 | E01=-4 | MATCH |
| E02_enum_class_neg | E02=-1 | E02=-1 | MATCH |
| E03_enum_auto_after_5 | E03=6 | E03=6 | MATCH |
| E04_enum_hex | E04=17 | E04=17 | MATCH |
| E05_enum_from_const | NONE | exit=1; syntax error: Enum values must be compile-time integers | RECORD |
| G01_constrained_explicit | G01=11 | G01=11 | MATCH |
| G02_constrained_typed_vars | G02=11 | G02=11 | MATCH |
| G03_unconstrained_literals | G03=11 | G03=11 | MATCH |
| G04_constrained_i64_vars | G04=11 | G04=11 | MATCH |
| G05_constrained_single | G05=5 | G05=5 | MATCH |
| G06_constrained_f32_explicit | G06=4 | G06=4 | MATCH |
| I01_class_public_field | I01=7 | I01=7 | MATCH |
| I02_class_default_private | NONE | I02=7 | RECORD |
| I03_struct_inherit | I03=7 | exit=1; syntax error: Expected token type: LeftBrace, found 'Colon' | DIFFERENT |
| I04_class_inherit_plain | I04=7 | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| I05_class_inherit_public_base | I05=7 | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| I06_inherit_method | I06=7 | exit=1; syntax error: Expected token type: LeftBrace, found 'Colon' | DIFFERENT |
| I07_derived_own_field | I07=3 | exit=1; syntax error: Expected token type: LeftBrace, found 'Colon' | DIFFERENT |
| I08_method_public | I08=1 | exit=1; syntax error: 'public' is a reserved keyword and can't be used as a field name. Try renaming it (e.g. 'isPublic'). | DIFFERENT |
| I09_field_public_struct | NONE | exit=1; syntax error: 'public' is a reserved keyword and can't be used as a field name. Try renaming it (e.g. 'isPublic'). | RECORD |
| K01_struct_default | K01=7 | K01=7 | MATCH |
| K02_struct_ctor_defaults | K02a=7,K02b=5 | K02a=7, K02b=5 | MATCH |
| K03_class_ctor | K03=5 | K03=5 | MATCH |
| K04_class_default_method | K04=7 | K04=7 | MATCH |
| K05_class_default_new | K05=7 | K05=7 | MATCH |
| K06_class_inherit_method | K06=7 | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| K07_class_derived_own | K07=3 | K07=3 | MATCH |
| K08_class_private_outside | NONE | K08=1 | RECORD |
| K09_class_private_via_getter | K09=5 | K09=5 | MATCH |
| K10_class_static | K10=5 | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| K11_class_override | K11=2 | K11=2 | MATCH |
| K12_class_virtual_dispatch | K12=2 | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| K13_class_delete_ctor | ERROR | exit=1; syntax error: Expected '=>' for return type, found 'Assign' | MATCH |
| K14_class_default_ctor | K14=3 | K14=3 | MATCH |
| K15_class_const_field | K15=5 | K15=5 | MATCH |
| K16_struct_method_default | K16=7 | K16=7 | MATCH |
| K17_struct_literal_defaults | K17a=1,K17b=9 | K17a=1, K17b=9 | MATCH |
| K18_class_literal | NONE | K18=1 | RECORD |
| L01_i8_lt_200 | L01=1 | L01=1 | MATCH |
| L02_i8_plus_200 | L02=300 | L02=300 | MATCH |
| L03_u8_eq_356 | L03=0 | L03=0 | MATCH |
| L04_int_eq_3e9 | L04=0 | L04=0 | MATCH |
| L05_i64_eq_3e9 | L05=1 | L05=1 | MATCH |
| L06_i8_vs_int_var | L06=0 | L06=0 | MATCH |
| L07_i16_lt_40000 | L07=1 | L07=1 | MATCH |
| M01_include_fn_value | M01=8 | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| M02_named_import_fn_value | M02=8 | M02=8 | MATCH |
| M03_star_import_fn_value | M03=8 | M03=8 | MATCH |
| M04_as_import_fn_value | M04=8 | M04=8 | MATCH |
| M05_local_fn_value | M05=8 | M05=8 | MATCH |
| N01_double_var_to_int | NONE | N01=3 | RECORD |
| N02_float_var_to_int | NONE | N02=3 | RECORD |
| N03_i64_to_i8 | NONE | N03=44 | RECORD |
| N04_int_to_u8 | NONE | N04=44 | RECORD |
| N05_char_65 | N05=65 | N05=65 | MATCH |
| N06_char_literal_A | N06=65 | N06=65 | MATCH |
| N07_char_from_int_var | NONE | N07=65 | RECORD |
| N08_char_200 | NONE | N08=-61 | RECORD |
| N09_char_cast_321 | NONE | N09=65 | RECORD |
| N10_char_neg3 | N10=-3 | N10=-3 | MATCH |
| O01_ret_overload_i64_first | NONE | O01=1 | RECORD |
| O02_ret_overload_target_int | NONE | O02=2 | RECORD |
| P01_packed_plain | P01=10 | P01=10 | MATCH |
| P02_unpacked_plain | P02=16 | P02=16 | MATCH |
| P03_packed_u8_u32 | P03=5 | P03=5 | MATCH |
| P04_packed_generic_u64 | P04=9 | P04=9 | MATCH |
| P05_packed_generic_offsetof | P05=1 | P05=1 | MATCH |
| P06_packed_generic_static_assert | NONE | P06=1 | RECORD |
| Q01_cast_i8_lt_200 | Q01=1 | Q01=1 | MATCH |
| Q02_cast_u8_eq_356 | Q02=0 | Q02=0 | MATCH |
| Q03_cast_i16_lt_40000 | Q03=1 | Q03=1 | MATCH |
| Q04_cast_u8_eq_int | Q04=1 | Q04=1 | MATCH |
| Q05_cast_u16_sum | Q05=70000 | Q05=70000 | MATCH |
| Q06_cast_u32_sum | Q06=6000000000 | Q06=6000000000 | MATCH |
| Q07_cast_u32_i64 | Q07=4000000000 | Q07=4000000000 | MATCH |
| Q08_cast_u16_i64 | Q08=40000 | Q08=40000 | MATCH |
| Q09_mask_workaround | Q09=200 | Q09=200 | MATCH |
| R01_ternary_u8_u8 | R01=200 | R01=200 | MATCH |
| R02_ternary_u8_lit | R02=200 | R02=200 | MATCH |
| R03_ternary_lit_i64 | R03=5 | R03=5 | MATCH |
| R04_ternary_u8_int | R04=200 | R04=200 | MATCH |
| R05_index_int | R05=7 | R05=7 | MATCH |
| R06_index_u16 | R06=7 | R06=7 | MATCH |
| R07_index_u8_cast | R07=7 | R07=7 | MATCH |
| R08_index_u8_small | R08=7 | R08=7 | MATCH |
| R09_widen_small_ok | R09=100 | R09=100 | MATCH |
| R10_widen_u8_to_int_literal_ctx | R10=200 | R10=200 | MATCH |
| S01_u8_200_to_i64 | S01=200 | S01=200 | MATCH |
| S02_u8_cast_i64 | S02=200 | S02=200 | MATCH |
| S03_u8_cast_int | S03=200 | S03=200 | MATCH |
| S04_u8_to_int_implicit | S04=200 | S04=200 | MATCH |
| S05_u8_gt_127 | S05=1 | S05=1 | MATCH |
| S06_u16_40000 | S06=40000 | S06=40000 | MATCH |
| S07_u32_4e9 | S07=4000000000 | S07=4000000000 | MATCH |
| S08_u32_to_u64 | S08=4000000000 | S08=4000000000 | MATCH |
| S09_u8_array_elem | S09=200 | S09=200 | MATCH |
| S10_u8_param | S10=200 | S10=200 | MATCH |
| S11_u8_field | S11=200 | S11=200 | MATCH |
| S12_u8_plus_int | S12=300 | S12=300 | MATCH |
| S13_u8_plus_u8_i64 | S13=260 | S13=260 | MATCH |
| S14_u8_plus_u8_cast | S14=260 | S14=260 | MATCH |
| S15_u16_plus_u16 | S15=70000 | S15=70000 | MATCH |
| S16_u8_cmp_u8 | S16=1 | S16=1 | MATCH |
| S17_u8_eq_int_var | S17=1 | S17=1 | MATCH |
| S18_u8_mul | S18=400 | S18=400 | MATCH |
| T01_i8_200 | T01=-56 | T01=-56 | MATCH |
| T02_i8_128 | T02=-128 | T02=-128 | MATCH |
| T03_i8_neg129 | T03=127 | T03=127 | MATCH |
| T04_u8_256 | T04=0 | T04=0 | MATCH |
| T05_u8_300 | T05=44 | T05=44 | MATCH |
| T06_u8_neg1 | T06=255 | T06=255 | MATCH |
| T07_i16_40000 | T07=-25536 | T07=-25536 | MATCH |
| T08_int_3e9 | T08=-1294967296 | T08=-1294967296 | MATCH |
| T09_u32_5e9 | T09=705032704 | T09=705032704 | MATCH |
| T10_u32_neg1 | T10=4294967295 | T10=4294967295 | MATCH |
| T11_i64_max | T11=9223372036854775807 | T11=9223372036854775807 | MATCH |
| T12_i64_over | NONE | T12=-9223372036854775808 | RECORD |
| T13_const_u8 | T13=44 | T13=44 | MATCH |
| T14_param_u8 | T14=44 | T14=44 | MATCH |
| T15_param_i8 | T15=-56 | T15=-56 | MATCH |
| T16_return_u8 | T16=44 | T16=44 | MATCH |
| T17_field_u8 | T17=44 | T17=44 | MATCH |
| T18_array_u8 | T18=44 | T18=44 | MATCH |
| T19_hex_ff_i8 | T19=-1 | T19=-1 | MATCH |
| T20_hex_1ff_u8 | T20=255 | T20=255 | MATCH |
| T21_u8_wrap_add | T21=4 | T21=4 | MATCH |
| T22_u8_promote | T22=260 | T22=260 | MATCH |
| T23_fold_i8 | T23=-56 | T23=-56 | MATCH |
| T24_infer_literal | T24=300 | T24=300 | MATCH |
| T25_reassign_keeps_type | T25=300 | T25=300 | MATCH |
| T26_ternary_i8 | T26=-56 | T26=-56 | MATCH |
| T27_float_to_int | ERROR | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | MATCH |
| T28_double_to_float | ERROR | T28=16777216 | DIFFERENT |
| T29_i64_to_int | ERROR | T29=705032704 | DIFFERENT |
| T30_u32_to_int | ERROR | T30=-294967296 | DIFFERENT |
| T31_cast_u8 | T31=44 | T31=44 | MATCH |
| T32_overload_tie | T32a=1,T32b=1,T32c=2 | T32a=1, T32b=1, T32c=2 | MATCH |
| T33_char_321 | T33=65 | T33=-59 | DIFFERENT |
| T34_shift_i64_expected | T34=2164260864 | T34=2164260864 | MATCH |
| T35_shift_in_expr | T35=-2130706176 | T35=-2130706176 | MATCH |
| T36_shift_i64_cast | T36=2164261120 | T36=2164261120 | MATCH |
| T37_cmp_u8_lit200 | T37=1 | T37=1 | MATCH |
| T38_cmp_i8_lit200 | T38=0 | T38=0 | MATCH |
| T39_lit_to_i64_param | T39=3000000000 | T39=3000000000 | MATCH |
| T40_fold_i64 | T40=3000000001 | T40=3000000001 | MATCH |
| T41_fold_int_overflow | NONE | T41=2147483648 | RECORD |
| U01_uncalled_undefined_call | NONE | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | RECORD |
| U02_uncalled_valid | U02=1 | U02=1 | MATCH |
| U03_uncalled_method_error | NONE | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | RECORD |
| U04_uncalled_generic_error | U04=1 | U04=1 | MATCH |
| U05_uncalled_wrong_argc | NONE | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | RECORD |
| U06_uncalled_undefined_var | NONE | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | RECORD |
| V01_ir_volatile_var | IR | exit=0; IR lines=51 | DIFFERENT (missing: load volatile / store volatile) |
| V02_ir_volatile_ptr | IR | exit=0; IR lines=53 | DIFFERENT (missing: load volatile / store volatile) |
| V03_ir_prefix_let | IR | exit=0; IR lines=51 | DIFFERENT (missing: load volatile / store volatile) |
| V04_ir_intrinsics | IR | exit=0; IR lines=52 | DIFFERENT (missing: load volatile / store volatile) |
| W01_u8_call_arg | W01=200 | W01=200 | MATCH |
| W02_u8_return | W02=200 | W02=200 | MATCH |
| W03_u8_ternary | W03=200 | W03=200 | MATCH |
| W04_u8_compound | W04=1200 | W04=1200 | MATCH |
| W05_u8_index | W05=7 | W05=7 | MATCH |
| W06_u8_ptr_offset | W06=7 | W06=7 | MATCH |
| W07_u8_eq_u8 | W07=1 | W07=1 | MATCH |
| W08_u8_to_f64 | W08=200 | W08=200 | MATCH |
| W09_u8_shl | W09=400 | W09=400 | MATCH |
| W10_u8_shr | W10=100 | W10=100 | MATCH |
| W11_u8_div | W11=66 | W11=66 | MATCH |
| W12_u8_mod | W12=4 | W12=4 | MATCH |
| W13_u8_ge_200 | W13=1 | W13=1 | MATCH |
| W14_u16_ops | W14a=13333,W14b=2 | W14a=13333, W14b=2 | MATCH |
| W15_u32_gt | W15=1 | W15=1 | MATCH |
| W16_u32_div | W16=2000000000 | W16=2000000000 | MATCH |
| W17_u32_shr | W17=2000000000 | W17=2000000000 | MATCH |
| W18_u32_mod | W18=3 | W18=3 | MATCH |
| W19_u32_to_f64 | W19=4000000000 | W19=4000000000 | MATCH |
| W20_u32_wrap_add | W20=1705032704 | W20=1705032704 | MATCH |
| W21_i8_negative_stays | W21=-56 | W21=-56 | MATCH |
| W22_i8_minus1_as_u8 | W22=255 | W22=255 | MATCH |
| W23_u8_to_u16 | W23=200 | W23=200 | MATCH |
| W24_u8_to_u32 | W24=200 | W24=200 | MATCH |
| W25_u8_to_u64 | W25=200 | W25=200 | MATCH |
| W26_u8_to_i16 | W26=200 | W26=200 | MATCH |
| W27_u16_to_int | W27=40000 | W27=40000 | MATCH |
| X01_include_launch_rel | X01=8 | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| X02_include_file_rel | X02=8 | X02=8 | MATCH |
| X03_include_dot_rel | X03=8 | X03=8 | MATCH |
| X04_import_launch_rel | X04=8 | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| X05_import_file_rel | X05=8 | X05=8 | MATCH |
| Y01_class_this_method | Y01=5 | Y01=5 | MATCH |
| Y02_class_ctor_noThis | Y02=5 | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| Y03_struct_new | Y03=7 | Y03=7 | MATCH |
| Y04_class_new_only | Y04=1 | Y04=1 | MATCH |
| Y05_class_new_field | Y05=7 | Y05=7 | MATCH |
| Y06_class_literal_simple | Y06=1 | Y06=1 | MATCH |
| Y07_struct_ctor_noarg_defaults | Y07=7 | Y07=7 | MATCH |
| Y08_derived_ptr_own | Y08=2 | Y08=2 | MATCH |
| Y09_base_ptr_cast | NONE | Y09=1 | RECORD |
| Y10_static_via_instance | NONE | Y10=5 | RECORD |
| Y11_const_before_public | NONE | Y11=5 | RECORD |
| Y12_plain_const_field | NONE | Y12=5 | RECORD |
| Y20_include_probes_prefix | NONE | exit=1; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | RECORD |
| Y21_import_probes_prefix | NONE | Y21=8 | RECORD |
| Z01_backtick_println | TEXT n=5 | exit=0; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| Z02_backtick_to_charptr | NONE | exit=0; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | RECORD |
| Z03_interp_u8 | TEXT 200 | exit=0; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| Z04_println_u8 | TEXT 200 | exit=0; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |
| Z05_println_u32 | TEXT 4000000000 | exit=0; [defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool | DIFFERENT |

## Output of every non-MATCH probe (first 8 lines)

### C03_enum_negative
expected: `ERROR`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### C04_private_field
expected: `C04=1`
```nsyntax error: 'private' is a reserved keyword and can't be used as a field name. Try renaming it (e.g. 'isPrivate').
  --> docs\examples\probes\omniscript_probes\probes/C04_private_field.os:14:14-21
  13 | 
  14 | struct S04 { private x: int = 1; }
     |              ^^^^^^^
  15 | 
Engine execution failed: Parsing failed with 1 error(s); nothing was compiled or executed.
```n
### C05_const_field_assign
expected: `C05=2`
```nsyntax error: 'const' is a reserved keyword and can't be used as a field name. Try renaming it (e.g. 'constant').
  --> docs\examples\probes\omniscript_probes\probes/C05_const_field_assign.os:14:14-19
  13 | 
  14 | struct S05 { const x: int = 1; }
     |              ^^^^^
  15 | 
Engine execution failed: Parsing failed with 1 error(s); nothing was compiled or executed.
```n
### C06_inheritance
expected: `C06a=7,C06b=7`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
type error: Type 'D06' has no member 'n'. Members: 
  --> docs\examples\probes\omniscript_probes\probes/C06_inheritance.os:19:18-21
  18 |     let d: D06;
  19 |     let a: i64 = d.n;
     |                  ^^^
```n
### C07_return_only_overload
expected: `ERROR`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### C12_volatile_prefix_let
expected: `ERROR`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### C15_ir_volatile_var
expected: `IR`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### C16_ir_volatile_ptr
expected: `IR`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### C22_uncalled_not_compiled
expected: `C22=1`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
type error: Cannot cast a char* to a Int32
  --> docs\examples\probes\omniscript_probes\probes/C22_uncalled_not_compiled.os:14:40-45
  13 | 
  14 | function bad22() => int { let x: int = "str"; return x; }
     |                                        ^^^^^
```n
### C25b_prototype
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### E05_enum_from_const
expected: `NONE`
```nsyntax error: Enum values must be compile-time integers
Engine execution failed: Parsing failed with 1 error(s); nothing was compiled or executed.
```n
### I02_class_default_private
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### I03_struct_inherit
expected: `I03=7`
```nsyntax error: Expected token type: LeftBrace, found 'Colon'
  --> docs\examples\probes\omniscript_probes\probes/I03_struct_inherit.os:15:12
  14 | struct Base03 { n: int = 7; }
  15 | struct D03 : Base03 { }
     |            ^
  16 | 
help: To resolve this:
1. Ensure the correct token is used
```n
### I04_class_inherit_plain
expected: `I04=7`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
type error: Type 'D04' has no member 'n'. Members: 
  --> docs\examples\probes\omniscript_probes\probes/I04_class_inherit_plain.os:19:18-21
  18 |     let d: D04;
  19 |     let v: i64 = d.n;
     |                  ^^^
```n
### I05_class_inherit_public_base
expected: `I05=7`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
type error: Type 'D05' has no member 'n'. Members: 
  --> docs\examples\probes\omniscript_probes\probes/I05_class_inherit_public_base.os:19:18-21
  18 |     let d: D05;
  19 |     let v: i64 = d.n;
     |                  ^^^
```n
### I06_inherit_method
expected: `I06=7`
```nsyntax error: Expected token type: LeftBrace, found 'Colon'
  --> docs\examples\probes\omniscript_probes\probes/I06_inherit_method.os:15:12
  14 | struct Base06 { get() => int { return 7; } }
  15 | struct D06 : Base06 { }
     |            ^
  16 | 
help: To resolve this:
1. Ensure the correct token is used
```n
### I07_derived_own_field
expected: `I07=3`
```nsyntax error: Expected token type: LeftBrace, found 'Colon'
  --> docs\examples\probes\omniscript_probes\probes/I07_derived_own_field.os:15:12
  14 | struct Base07 { n: int = 7; }
  15 | struct D07 : Base07 { m: int = 3; }
     |            ^
  16 | 
help: To resolve this:
1. Ensure the correct token is used
```n
### I08_method_public
expected: `I08=1`
```nsyntax error: 'public' is a reserved keyword and can't be used as a field name. Try renaming it (e.g. 'isPublic').
  --> docs\examples\probes\omniscript_probes\probes/I08_method_public.os:14:14-20
  13 | 
  14 | struct S08 { public get() => int { return 1; } }
     |              ^^^^^^
  15 | 
Engine execution failed: Parsing failed with 1 error(s); nothing was compiled or executed.
```n
### I09_field_public_struct
expected: `NONE`
```nsyntax error: 'public' is a reserved keyword and can't be used as a field name. Try renaming it (e.g. 'isPublic').
  --> docs\examples\probes\omniscript_probes\probes/I09_field_public_struct.os:14:14-20
  13 | 
  14 | struct S09 { public n: int = 1; }
     |              ^^^^^^
  15 | 
Engine execution failed: Parsing failed with 1 error(s); nothing was compiled or executed.
```n
### K06_class_inherit_method
expected: `K06=7`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
semantic error: Method 'D06.get' not found in scope
  --> docs\examples\probes\omniscript_probes\probes/K06_class_inherit_method.os:19:18-25
  18 |     let d: D06;
  19 |     let v: i64 = d.get();
     |                  ^^^^^^^
```n
### K08_class_private_outside
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### K10_class_static
expected: `K10=5`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### K12_class_virtual_dispatch
expected: `K12=2`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
type error: Type mismatch for variable 'p'
Expected: '* V12'
Got: '* W12'
  --> docs\examples\probes\omniscript_probes\probes/K12_class_virtual_dispatch.os:19:5-20
  18 |     let w: W12;
```n
### K18_class_literal
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### M01_include_fn_value
expected: `M01=8`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
runtime error: Failed to read file: 'probes/helper_mod.os'
  --> docs\examples\probes\omniscript_probes\probes/M01_include_fn_value.os:14:1-31
  13 | 
  14 | include "probes/helper_mod.os";
     | ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
```n
### N01_double_var_to_int
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### N02_float_var_to_int
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### N03_i64_to_i8
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### N04_int_to_u8
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### N07_char_from_int_var
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### N08_char_200
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### N09_char_cast_321
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### O01_ret_overload_i64_first
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### O02_ret_overload_target_int
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### P06_packed_generic_static_assert
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### T12_i64_over
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### T28_double_to_float
expected: `ERROR`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### T29_i64_to_int
expected: `ERROR`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### T30_u32_to_int
expected: `ERROR`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### T33_char_321
expected: `T33=65`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### T41_fold_int_overflow
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### U01_uncalled_undefined_call
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
semantic error: Callable 'nothere01' not found
  --> docs\examples\probes\omniscript_probes\probes/U01_uncalled_undefined_call.os:14:32-43
  13 | 
  14 | function u01() => int { return nothere01(); }
     |                                ^^^^^^^^^^^
```n
### U03_uncalled_method_error
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
type error: Cannot cast a char* to a Int32
  --> docs\examples\probes\omniscript_probes\probes/U03_uncalled_method_error.os:14:40-43
  13 | 
  14 | struct S03 { f() => int { let x: int = "s"; return x; } }
     |                                        ^^^
```n
### U05_uncalled_wrong_argc
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
semantic error: Too many positional arguments provided
  --> docs\examples\probes\omniscript_probes\probes/U05_uncalled_wrong_argc.os:15:41
  14 | function one05(a: int) => int { return a; }
  15 | function u05() => int { return one05(1, 2); }
     |                                         ^
```n
### U06_uncalled_undefined_var
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
type error: Symbol 'zzz' could not be resolved in scope 'u06'
  --> docs\examples\probes\omniscript_probes\probes/U06_uncalled_undefined_var.os:14:32-35
  13 | 
  14 | function u06() => int { return zzz; }
     |                                ^^^
```n
### V01_ir_volatile_var
expected: `IR`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### V02_ir_volatile_ptr
expected: `IR`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### V03_ir_prefix_let
expected: `IR`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### V04_ir_intrinsics
expected: `IR`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### X01_include_launch_rel
expected: `X01=8`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
runtime error: Failed to read file: '@PROBES@/helper_mod.os'
  --> docs\examples\probes\omniscript_probes\probes/X01_include_launch_rel.os:14:1-33
  13 | 
  14 | include "@PROBES@/helper_mod.os";
     | ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
```n
### X04_import_launch_rel
expected: `X04=8`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
runtime error: Module '@PROBES@/helper_mod.os' not found.
  --> docs\examples\probes\omniscript_probes\probes/X04_import_launch_rel.os:14:1-45
  13 | 
  14 | module H04 = import "@PROBES@/helper_mod.os";
     | ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
```n
### Y02_class_ctor_noThis
expected: `Y02=5`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
type error: Variable 'n' was not declared in scope 'C02.constructor'
  --> docs\examples\probes\omniscript_probes\probes/Y02_class_ctor_noThis.os:15:54-59
  14 | 
  15 | class C02 { public n: int = 0; constructor(v: int) { n = v; } }
     |                                                      ^^^^^
```n
### Y09_base_ptr_cast
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### Y10_static_via_instance
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### Y11_const_before_public
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### Y12_plain_const_field
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### Y20_include_probes_prefix
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
runtime error: Failed to read file: 'probes/helper_mod.os'
  --> docs\examples\probes\omniscript_probes\probes/Y20_include_probes_prefix.os:15:1-31
  14 | 
  15 | include "probes/helper_mod.os";
     | ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
```n
### Y21_import_probes_prefix
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### Z01_backtick_println
expected: `TEXT n=5`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### Z02_backtick_to_charptr
expected: `NONE`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### Z03_interp_u8
expected: `TEXT 200`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### Z04_println_u8
expected: `TEXT 200`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
### Z05_println_u32
expected: `TEXT 4000000000`
```n[defaults] exit0: var=Sink.defaultColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.colorSet value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] exit0: var=Console.useColor value=N10Omniscript9PrimitiveIbEE nullInit=0 type=Bool
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
[defaults] type=Str.String emitted=1 zeroArg=0 elems=4
[defaults] local 'b' value=N10Omniscript14NullExpressionE nullInit=1 type=Char[64]
[defaults] exit1: not a named struct type
[defaults] local 's' value=N10Omniscript14NullExpressionE nullInit=1 type=Str.String
```n
