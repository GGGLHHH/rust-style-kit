// 每条 lint 至少违反一次。tests/run.sh 查模板里的每一条都报了 —— clippy 改名、废弃、改了默认行为,这里就会红。
// missing_docs:crate 没有文档,下面的公开项也没有。
use std::collections::*; // wildcard_imports
use std::fmt::Write as _;
use std::rc::Rc;
use std::sync::{Mutex, PoisonError};

pub enum Shape { Circle, Square } // exhaustive_enums
pub struct Point { pub x: i32, pub y: i32 } // exhaustive_structs

pub fn absolute_paths() -> std::collections::btree_map::BTreeMap<u8, u8> { std::collections::BTreeMap::new() }
pub fn redundant_clone() -> usize { let s = String::from("a"); let t = s.clone(); t.len() }
pub fn implicit_clone(v: &Vec<u8>) -> Vec<u8> { v.to_vec() }
pub fn rc_buffer(text: Rc<String>) -> usize { text.len() }
pub fn ref_option(value: &Option<String>) -> bool { value.is_some() }
pub fn fn_params_excessive_bools(a: bool, b: bool) { println!("{a}{b}"); }
pub fn must_use_candidate(a: i32) -> i32 { a + 1 }
pub fn missing_panics_doc(a: Option<i32>) -> i32 { a.expect("有值") }
pub fn unwrap_used(a: Option<i32>) -> i32 { a.unwrap() }
pub fn missing_assert_message(a: i32) { assert!(a > 0); }
pub fn needless_for_each(values: &[i32]) { values.iter().for_each(|value| { println!("{value}"); }); }
pub fn format_push_string(out: &mut String, n: i32) { out.push_str(&format!("{n}")); let _ = write!(out, "x"); }
pub fn match_wildcard(shape: Shape) -> i32 { match shape { Shape::Circle => 1, _ => 2 } }
pub fn missing_errors_doc() -> Result<(), String> { Err(String::new()) }
pub fn unsafe_code(p: *const i32) -> i32 { unsafe { *p } } // 还有 undocumented_unsafe_blocks
#[allow(dead_code)] // allow_attributes、allow_attributes_without_reason
fn allowed() {}
pub fn dbg_macro() { dbg!(1); }
pub fn todo() { todo!() }
pub fn unimplemented() { unimplemented!() }
pub fn poison(lock: &Mutex<i32>) -> i32 { *lock.lock().unwrap_or_else(PoisonError::into_inner) } // disallowed_methods
pub fn catch() -> bool { std::panic::catch_unwind(|| 1).is_ok() } // disallowed_methods

#[derive(Clone)]
pub struct Builder;
impl Builder {
    pub fn name(self) -> Self { self } // return_self_not_must_use
}
pub fn maps() -> HashMap<u8, u8> { HashMap::new() }
