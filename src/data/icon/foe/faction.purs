module ToA.Data.Icon.Foe.Faction
  ( Faction(..)
  , _template
  , _mechanic
  , _keywords

  , FactionMechanic(..)
  , _encounter
  , _variants
  , FactionVariant(..)
  , FactionTemplate(..)
  ) where

import ToA.Prelude

import Data.Lens (Lens')
import Data.Lens.Iso.Newtype (_Newtype)
import Data.Newtype (class Newtype)

import ToA.Data.Icon.Colour (class Coloured)
import ToA.Data.Icon.Description (class Described)
import ToA.Data.Icon.Name (class Named, Name)
import ToA.Data.Icon.Markup (Markup)
import ToA.Data.Icon.Sign (class Signed, Sign)
import ToA.Data.Icon.Trait (class Traited)

import ToA.Data.Icon.Foe.Trait (FoeTrait)

import ToA.Util.Optic (key)

newtype FactionTemplate = FactionTemplate
  { description :: Markup
  , traits :: Array Name
  }

derive instance Newtype FactionTemplate _

instance Described FactionTemplate where
  _desc = _Newtype <<< key @"description"

instance Traited FactionTemplate (Array Name) where
  _trait = _Newtype <<< key @"traits"

newtype FactionVariant = FactionVariant
  { name :: Name
  , description :: Markup
  , traits :: Array FoeTrait
  }

derive instance Newtype FactionVariant _

instance Named FactionVariant where
  _name = _Newtype <<< key @"name"

instance Described FactionVariant where
  _desc = _Newtype <<< key @"description"

instance Traited FactionVariant (Array FoeTrait) where
  _trait = _Newtype <<< key @"traits"

newtype FactionMechanic = FactionMechanic
  { name :: Name
  , description :: Markup
  , encounter :: Array FoeTrait
  , traits :: Array FoeTrait
  , variants :: Array FactionVariant
  }

derive instance Newtype FactionMechanic _

instance Named FactionMechanic where
  _name = _Newtype <<< key @"name"

instance Described FactionMechanic where
  _desc = _Newtype <<< key @"description"

instance Traited FactionMechanic (Array FoeTrait) where
  _trait = _Newtype <<< key @"traits"

_encounter :: Lens' FactionMechanic (Array FoeTrait)
_encounter = _Newtype <. key @"encounter"

_variants :: Lens' FactionMechanic (Array FactionVariant)
_variants = _Newtype <. key @"variants"

newtype Faction = Faction
  { name :: Name
  , colour :: Name
  , sign :: Sign
  , description :: Markup
  , template :: FactionTemplate
  , mechanic :: FactionMechanic
  , keywords :: Array Name
  }

derive instance Newtype Faction _

instance Eq Faction where
  eq (Faction { name: a }) (Faction { name: b }) = a == b

instance Named Faction where
  _name = _Newtype <<< key @"name"

instance Coloured Faction where
  _colour = _Newtype <<< key @"colour"

instance Signed Faction where
  _sign = _Newtype <<< key @"sign"

instance Described Faction where
  _desc = _Newtype <<< key @"description"

_template :: Lens' Faction FactionTemplate
_template = _Newtype <. key @"template"

_mechanic :: Lens' Faction FactionMechanic
_mechanic = _Newtype <. key @"mechanic"

_keywords :: Lens' Faction (Array Name)
_keywords = _Newtype <. key @"keywords"
