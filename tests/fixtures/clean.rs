//! 照规范写的代码,两种模板下都不该有任何警告。

use std::fmt;
use std::sync::{Mutex, MutexGuard};

/// 能见度。两个状态,以后也不会多。
#[expect(
    clippy::exhaustive_enums,
    reason = "指南例外:Enums with two states that could be Booleans"
)]
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Visibility {
    /// 看得见。
    Visible,
    /// 藏起来。
    Hidden,
}

/// 计数器的锁中毒了。
#[derive(Clone, Copy, Debug)]
pub struct Poisoned(());

impl fmt::Display for Poisoned {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("计数器的锁中毒")
    }
}

/// 计数器。
#[derive(Debug, Default)]
pub struct Counter {
    value: Mutex<u64>,
}

impl Counter {
    /// 从零开始。
    #[must_use]
    pub fn new() -> Self {
        Self::default()
    }

    /// 加一,返回加完的值。
    ///
    /// # Errors
    ///
    /// 锁中毒 → [`Poisoned`]:不读里面的数据。
    pub fn increment(&self) -> Result<u64, Poisoned> {
        let mut value = self.lock()?;
        *value += 1;
        Ok(*value)
    }

    fn lock(&self) -> Result<MutexGuard<'_, u64>, Poisoned> {
        self.value.lock().map_err(|_| Poisoned(()))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn counts() {
        let counter = Counter::new();
        counter.increment().unwrap();
        assert_eq!(counter.increment().unwrap(), 2);
        assert!(Visibility::Visible != Visibility::Hidden);
    }
}
