module ToA.Data.Icon.Class
  ( class Classed
  , _class
  ) where

import Data.Lens (Lens')

class Classed a b | a -> b where
  _class :: Lens' a b
