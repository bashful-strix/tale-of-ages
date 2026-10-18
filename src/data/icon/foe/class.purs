module ToA.Data.Icon.Foe.Class
  ( FoeClass(..)
  , FoeClassData
  , _Single
  , _Multiple
  , _Scaled
  , _hp
  , _maxVigor
  , _defense
  , _move
  , _members
  ) where

import ToA.Prelude

import Data.Function (on)
import Data.Lens (Lens', Prism', lensStore, lens', prism', view)
import Data.Maybe (Maybe(..))

import ToA.Data.Icon.Ability (class Abilitied)
import ToA.Data.Icon.Colour (class Coloured)
import ToA.Data.Icon.Description (class Described)
import ToA.Data.Icon.Name (class Named, Name, _name)
import ToA.Data.Icon.Markup (Markup)
import ToA.Data.Icon.Trait (class Traited)

import ToA.Data.Icon.Foe.Ability (FoeAbility)
import ToA.Data.Icon.Foe.Trait (FoeTrait)

import ToA.Util.Optic (key)

type FoeClassData r =
  ( name :: Name
  , colour :: Name
  , description :: Markup
  , hp :: Int
  , maxVigor :: Maybe Int
  , defense :: Int
  , move :: Int
  , traits :: Array FoeTrait
  , abilities :: Array FoeAbility
  | r
  )

data FoeClass
  = Single { | FoeClassData + () }
  | Multiple { members :: Int | FoeClassData + () }
  | Scaled { | FoeClassData + () }

instance Eq FoeClass where
  eq = eq `on` view _name

instance Named FoeClass where
  _name = lens' case _ of
    Single a -> map Single <$> lensStore k a
    Multiple a -> map Multiple <$> lensStore k a
    Scaled a -> map Scaled <$> lensStore k a
    where
    k = key @"name"

instance Coloured FoeClass where
  _colour = lens' case _ of
    Single a -> map Single <$> lensStore k a
    Multiple a -> map Multiple <$> lensStore k a
    Scaled a -> map Scaled <$> lensStore k a
    where
    k = key @"colour"

instance Described FoeClass where
  _desc = lens' case _ of
    Single a -> map Single <$> lensStore k a
    Multiple a -> map Multiple <$> lensStore k a
    Scaled a -> map Scaled <$> lensStore k a
    where
    k = key @"description"

instance Traited FoeClass (Array FoeTrait) where
  _trait = lens' case _ of
    Single a -> map Single <$> lensStore k a
    Multiple a -> map Multiple <$> lensStore k a
    Scaled a -> map Scaled <$> lensStore k a
    where
    k = key @"traits"

instance Abilitied FoeClass (Array FoeAbility) where
  _abilities = lens' case _ of
    Single a -> map Single <$> lensStore k a
    Multiple a -> map Multiple <$> lensStore k a
    Scaled a -> map Scaled <$> lensStore k a
    where
    k = key @"abilities"

_Single :: Prism' FoeClass { | FoeClassData + () }
_Single = prism' Single case _ of
  Single f -> Just f
  _ -> Nothing

_Multiple :: Prism' FoeClass { members :: Int | FoeClassData + () }
_Multiple = prism' Multiple case _ of
  Multiple f -> Just f
  _ -> Nothing

_Scaled :: Prism' FoeClass { | FoeClassData + () }
_Scaled = prism' Scaled case _ of
  Scaled f -> Just f
  _ -> Nothing

_hp :: Lens' FoeClass Int
_hp = lens' case _ of
  Single a -> map Single <$> lensStore k a
  Multiple a -> map Multiple <$> lensStore k a
  Scaled a -> map Scaled <$> lensStore k a
  where
  k =  key @"hp"

_maxVigor :: Lens' FoeClass (Maybe Int)
_maxVigor = lens' case _ of
  Single a -> map Single <$> lensStore k a
  Multiple a -> map Multiple <$> lensStore k a
  Scaled a -> map Scaled <$> lensStore k a
  where
  k = key @"maxVigor"

_defense :: Lens' FoeClass Int
_defense = lens' case _ of
  Single a -> map Single <$> lensStore k a
  Multiple a -> map Multiple <$> lensStore k a
  Scaled a -> map Scaled <$> lensStore k a
  where
  k = key @"defense"

_move :: Lens' FoeClass Int
_move = lens' case _ of
  Single a -> map Single <$> lensStore k a
  Multiple a -> map Multiple <$> lensStore k a
  Scaled a -> map Scaled <$> lensStore k a
  where
  k = key @"move"

_members :: Lens' { members :: Int | FoeClassData + () } Int
_members = key @"members"
