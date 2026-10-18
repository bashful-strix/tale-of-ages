module ToA.Page.Foes
  ( foesPage
  ) where

import ToA.Prelude

import Color (lighten)
import CSS (backgroundColor)

import Data.Foldable (elem)
import Data.Lens
  ( (^.)
  , (^?)
  , (.=)
  , elemOf
  , has
  , is
  , view
  , filtered
  , folded
  , only
  , to
  , traversed
  , _Just
  )
import Data.Lens.Common (simple)
import Data.Lens.Iso.Newtype (_Newtype)
import Data.Maybe (Maybe, fromMaybe)
import Data.Monoid (guard)

import Halogen as H
import Halogen.HTML as HD
import Halogen.HTML.CSS (style)
import Halogen.HTML.Events as HE
import Halogen.HTML.Properties as HP
import Halogen.Store.Connect (Connected, connect)
import Halogen.Store.Monad (class MonadStore)
import Halogen.Store.Select (selectEq)

import Web.UIEvent.MouseEvent (MouseEvent)

import ToA.Capability.Navigate (class Navigate, navigate)
import ToA.Data.Route (Route(..), FoePath(..), FoeCategory(..))
import ToA.Data.Store (Store, StoreAction)

import ToA.Data.Icon (Icon)
import ToA.Data.Icon.Ability (_abilities)
import ToA.Data.Icon.Colour (_colour, _value)
import ToA.Data.Icon.Description (_desc)
import ToA.Data.Icon.Name (class Named, _name)
import ToA.Data.Icon.Sign (_sign)
import ToA.Data.Icon.Trait (_trait)

import ToA.Data.Icon.Foe.Class
  ( _Multiple
  , _Scaled
  , _defense
  , _hp
  , _maxVigor
  , _members
  , _move
  )
import ToA.Data.Icon.Foe.Faction
  ( _encounter
  , _keywords
  , _mechanic
  , _template
  )
import ToA.Data.Icon.Foe.Job
  ( _Elite
  , _Foe
  , _Legend
  , _Mob
  , _faction
  )
import ToA.Data.Icon.Foe.Trait
  ( _FoeTrait
  , _RoundAction
  )

import ToA.Component.Markup (markup, printMarkup)
import ToA.Component.Encounter (renderFoe, renderFoeAbility, renderTrait)
import ToA.Util.Html (css, hr)
import ToA.Util.Optic ((^::), (#~), key)
import ToA.Util.Style as S

viewName :: ∀ a. Named a => a -> String
viewName = view (_name <<< _Newtype)

data Action
  = Receive (Connected Icon FoePath)
  | Navigate Route (Maybe MouseEvent)
  | SetOpen Boolean

foesPage
  :: ∀ q o m
   . MonadStore StoreAction Store m
  => Navigate m
  => H.Component q FoePath o m
foesPage =
  connect (selectEq _.icon) $ H.mkComponent
    { initialState: \{ context, input } ->
        { icon: context
        , path: input
        , open: false
        }
    , render
    , eval: H.mkEval H.defaultEval
        { handleAction = act
        , receive = pure <<< Receive
        }
    }
  where

  _open = key @"open"

  act = case _ of
    Receive { context, input } ->
      H.modify_ _ { icon = context, path = input }
    Navigate r e -> navigate r e
    SetOpen open -> _open .= open

  render { icon, path, open } =
    HD.div
      [ css [ "flex", "grow", "gap-2" ] ]
      [ HD.nav
          [ css
              [ "flex"
              , "flex-col"
              , "shrink-0"
              , "overflow-hidden"
              , "transition-[width]"
              , "ease-in-out"
              , "z-50"
              , "bg-stone-400"
              , "dark:bg-stone-800"
              , if open then "w-44" else "w-8"
              ]
          , HE.onMouseEnter \_ -> SetOpen true
          , HE.onMouseLeave \_ -> SetOpen false
          ]
          [ HD.button
              [ css
                  [ "flex"
                  , "shrink-0"
                  , "h-8"
                  , "pl-2"
                  , "items-center"
                  , "justify-items-center"
                  , "text-center"
                  , "cursor-pointer"
                  ]
              , HP.type_ HP.ButtonButton
              , HE.onClick \_ -> SetOpen (not open)
              ]
              [ HD.span
                  [ css
                      [ if open then "icon-[fa7-solid--chevron-left]"
                        else "icon-[fa7-solid--chevron-right]"
                      ]
                  ]
                  []
              ]

          , renderFoeList open icon
          ]

      , HD.div
          [ css [ "flex", "flex-col", "grow", "gap-2", "max-h-dvh" ] ] $ join
          [ guard open
              [ HD.div
                  [ css
                      [ "w-full"
                      , "h-full"
                      , "fixed"
                      , "transition"
                      , "ease-in-out"
                      , "bg-black/20"
                      ]
                  , HE.onClick \_ -> SetOpen false
                  ]
                  []
              ]
          , case path of
              NoFoe ->
                [ HD.div
                    [ css [ "flex", "flex-col", "grow", "overflow-y-auto" ] ]
                    [ renderClasses icon ]
                ]
              WithFaction f ->
                [ HD.div
                    [ css [ "flex", "flex-col", "grow", "overflow-y-auto" ] ]
                    $ renderFaction icon f
                ]
              WithFoeCategory f c ->
                [ HD.div
                    [ css [ "flex", "flex-col", "grow", "overflow-y-auto" ] ]
                    [ renderFoes icon f c ]
                ]
          ]
      ]

  renderFoeList open { colours, factions } =
    HD.ol
      [ css
          [ "flex"
          , "flex-col"
          , "overflow-x-hidden"
          , "overflow-y-auto"
          , "scrollbar-none"
          , "text-nowrap"
          , "text-black"
          ]
      ]
      $ append
          [ HD.li []
              [ HD.a
                  [ css $ S.interactable <>
                      [ "flex"
                      , "gap-x-2"
                      , "items-center"
                      ]
                  , HE.onClick $ Navigate (Foes NoFoe) <<< pure
                  ]
                  [ HD.span
                      [ css
                          [ "shrink-0"
                          , "size-8"
                          , "icon-[game-icons--brute]"
                          ]
                      ]
                      []
                  , HD.span [ css [ "grow" ] ] [ HD.text "Reference" ]
                  ]
              ]
          ]
      $ factions
      <#> \fa ->
        let
          col = colours
            ^? traversed
              <<< filtered (_name `elemOf` (fa ^. _colour))
              <<< _value
        in
          HD.li
            [ style $ fromMaybe (pure unit) $ backgroundColor <$> col ]
            [ HD.a
                [ css
                    [ "flex"
                    , "gap-x-2"
                    , "items-center"
                    , "cursor-pointer"
                    , "hover:backdrop-brightness-80"
                    , "focus:backdrop-brightness-80"
                    ]
                , HE.onClick
                    $ Navigate
                        (Foes $ WithFaction (fa ^. _name))
                    <<< pure
                ]
                [ HD.span
                    [ css
                        [ "shrink-0"
                        , "size-8"
                        , fa ^. _sign <<< _Newtype
                        ]
                    ]
                    []
                , HD.span [ css [ "grow" ] ] [ HD.text $ viewName fa ]
                ]

            , HD.ol []
                $ [ Mob, Foe, Elite, Legend ]
                <#> \fc ->
                  HD.li
                    [ style $ fromMaybe (pure unit)
                        $ (backgroundColor <<< lighten 0.2)
                        <$> col
                    ]
                    [ HD.a
                        [ css
                            [ "flex"
                            , "gap-x-2"
                            , "items-center"
                            , "cursor-pointer"
                            , "hover:backdrop-brightness-80"
                            , "focus:backdrop-brightness-80"
                            ]
                        , HE.onClick
                            $ Navigate (Foes $ WithFoeCategory (fa ^. _name) fc)
                            <<< pure
                        ]
                        [ HD.span
                            [ css [ "relative", "shrink-0" ] ]
                            [ HD.span
                                [ css
                                    [ "size-8"
                                    , guard (not open) "split-left"
                                    , fa ^. _sign <<< _Newtype
                                    ]
                                ]
                                []
                            , HD.span
                                [ css
                                    [ "relative"
                                    , "transition-[left]"
                                    , if open then "left-0" else "-left-8"
                                    , "size-8"
                                    , guard (not open) "split-right"
                                    , case fc of
                                        Mob -> "icon-[game-icons--meeple-army]"
                                        Foe -> "icon-[game-icons--meeple-group]"
                                        Elite -> "icon-[game-icons--meeple]"
                                        Legend ->
                                          "icon-[game-icons--meeple-king]"
                                    ]
                                ]
                                []
                            ]
                        , HD.span [ css [ "grow" ] ] [ HD.text $ show fc ]
                        ]
                    ]
            ]

  renderClasses icon@{ colours, foeClasses } =
    HD.div
      [ css [ "flex", "flex-col", "gap-2" ] ]
      [ HD.h3
          [ css
              [ "flex"
              , "gap-x-2"
              , "items-center"
              , "justify-between"
              , "px-2"
              , "text-white"
              , "font-bold"
              ]
          ]
          [ HD.text "Foe Reference" ]

      , hr

      , HD.div
          [ css
              [ "grid"
              , "grid-cols-[repeat(auto-fit,minmax(min(300px,100%),1fr))]"
              , "gap-x-4"
              , "gap-y-6"
              ]
          ]
          $ foeClasses
          # folded
          #~ \c ->
            [ HD.div
                [ css $ S.surface <> [ "flex", "flex-col", "flex-1" ] ] $ join
                [ [ HD.div
                      [ css $ S.surfaceBar <> [ "flex", "mb-2" ] ]
                      [ HD.span
                          [ css [ "text-white", "font-bold" ]
                          , style $ fromMaybe (pure unit) $ backgroundColor
                              <$> colours
                              ^? traversed
                                <. filtered (view _name >>> eq (c ^. _colour))
                                <. _value
                          ]
                          [ HD.text $ c ^. _name <. _Newtype ]
                      ]
                  ]

                , [ HD.div []
                      [ HD.span
                          [ css [ "font-bold" ] ]
                          [ HD.text "HP: " ]
                      , HD.text $ c # _hp #~ \hp -> show hp <>
                          ( guard (c # is _Scaled)
                              (" / player (min " <> (show $ hp * 2) <> ")")
                          )
                      ]
                  ]

                , c # _hp <. to (_ / 4) <. filtered (_ > 0) #~ \bv ->
                    [ HD.div []
                        [ HD.span
                            [ css [ "font-bold" ] ]
                            [ HD.text "25%: " ]
                        , HD.text $ show bv <>
                            ( guard (c # is _Scaled)
                                (" (min " <> (show $ bv * 2) <> ")")
                            )
                        ]
                    ]

                , c # _maxVigor <. _Just #~ \mv ->
                    [ HD.div []
                        [ HD.span
                            [ css [ "font-bold" ] ]
                            [ HD.text "Max Vigor: " ]
                        , HD.text $ show mv <>
                            (guard (c # is _Multiple) " on each member")
                        ]
                    ]

                , c # _Multiple <. _members #~ \m ->
                    [ HD.div []
                        [ HD.span
                            [ css [ "font-bold" ] ]
                            [ HD.text "Members: " ]
                        , HD.text $ show m <> " / player"
                        ]
                    ]

                , [ HD.div []
                      [ HD.span
                          [ css [ "font-bold" ] ]
                          [ HD.text "Defense: " ]
                      , HD.text $ c ^. _defense <. to show
                      ]
                  ]

                , [ HD.div []
                      [ HD.span
                          [ css [ "font-bold" ] ]
                          [ HD.text "Free Move: " ]
                      , HD.text $ c ^. _move <. to show
                      ]
                  ]

                , guard (c # has (_trait <. folded <. _FoeTrait))
                    [ hr
                    , HD.div
                        [ css [ "flex", "flex-col", "gap-2" ] ]
                        $ c
                        ^:: _trait
                        <. folded
                        <. filtered (has _FoeTrait)
                        <. to (renderTrait icon)
                    ]

                , guard (c # has (_trait <. folded <. _RoundAction))
                    [ hr
                    , HD.div
                        [ css [ "flex", "flex-col", "gap-2" ] ]
                        $ c
                        ^:: _trait
                        <. folded
                        <. filtered (has _RoundAction)
                        <. to (renderTrait icon)
                    ]

                , guard (c # has (_abilities <. folded))
                    [ hr
                    , HD.div
                        [ css [ "flex", "flex-col", "gap-2" ] ]
                        $ c ^. _abilities >>= renderFoeAbility icon
                    ]
                ]
            ]
      ]

  renderFaction icon@{ factions, keywords } name =
    factions # traversed <<< filtered (has (_name <<< only name)) #~ \fa ->
      [ HD.div
          [ css [ "flex", "flex-col", "gap-2" ] ]
          [ HD.h3
              [ css
                  [ "flex"
                  , "gap-x-2"
                  , "items-center"
                  , "justify-between"
                  , "px-2"
                  , "text-white"
                  , "font-bold"
                  ]
              ]
              [ HD.text $ viewName fa
              , HD.span [ css [ "size-8", fa ^. _sign <<< _Newtype ] ] []
              ]
          ]

      , hr

      , HD.div
          [ css [ "flex", "flex-col", "sm:flex-row", "gap-2" ] ]
          [ HD.div
              [ css [ "flex-1", "flex", "flex-col", "gap-2" ] ]
              [ HD.div
                  [ css $ S.surface <> [ "flex-1", "pl-2" ] ]
                  [ HD.p [ css [ "italic" ] ] [ fa # _desc #~ markup icon ] ]

              , HD.div
                  [ css $ S.surface <> [ "flex", "flex-col" ] ]
                  [ HD.h3
                      [ css $ S.surfaceBar <> [ "font-bold" ] ]
                      [ HD.text "Keywords" ]
                  , HD.div
                      [ css [ "pl-2" ] ]
                      [ HD.ol []
                          $ keywords
                          ^:: traversed
                          <<< filtered
                            (view (_name <<< to (elem ~$ (fa ^. _keywords))))
                          <<< to \k ->
                            HD.li
                              [ HP.title $ printMarkup $ k ^. _desc
                              , css [ "italic", "underline" ]
                              ]
                              [ HD.text $ k ^. _name <<< _Newtype ]
                      ]
                  ]
              ]

          , HD.div
              [ css [ "flex-1", "flex", "flex-col", "md:flex-row", "gap-2" ] ]
              [ HD.div
                  [ css $ S.surface <> [ "flex-1" ] ]
                  [ HD.h4
                      [ css $ S.surfaceBar <> [ "font-bold" ] ]
                      [ HD.text "Faction Template" ]
                  , HD.div
                      [ css [ "pl-2" ] ] $ join
                      [ [ fa # _template <. _desc #~ markup icon ]
                      , guard (fa # has (_template <. _trait <. folded))
                          [ HD.div
                              [ css [ "mt-2", "font-bold" ] ]
                              [ HD.text "Traits" ]
                          , HD.ul
                              [ css [ "list-disc", "ml-4" ] ]
                              $ fa
                              # _template
                              <. _trait
                              <. folded
                              <. simple _Newtype
                              #~ \t -> [ HD.li [] [ HD.text t ] ]
                          ]
                      ]
                  ]

              , HD.div
                  [ css $ S.surface <> [ "flex-1" ] ]
                  [ HD.h4
                      [ css $ S.surfaceBar <>
                          [ "flex", "justify-between", "gap-x-2" ]
                      ]
                      [ HD.span
                          [ css [ "font-bold" ] ]
                          [ HD.text $ "Special Mechanic" ]
                      , HD.span []
                          [ HD.text $ fa ^. _mechanic <. _name <. _Newtype ]
                      ]
                  , HD.div
                      [ css [ "pl-2" ] ] $ join
                      [ [ fa # _mechanic <. _desc #~ markup icon ]
                      , guard (fa # has (_mechanic <. _encounter <. folded))
                          [ HD.div
                              [ css [ "mt-2", "font-bold" ] ]
                              [ HD.text "Encounter Traits" ]
                          , HD.ul
                              [ css [ "list-disc", "ml-4" ] ]
                              $ fa
                              # _mechanic
                              <. _encounter
                              <. folded
                              #~ \t -> [ HD.li [] [ renderTrait icon t ] ]
                          ]
                      , guard (fa # has (_mechanic <. _trait <. folded))
                          [ HD.div
                              [ css [ "mt-2", "font-bold" ] ]
                              [ HD.text "Foe Traits" ]
                          , HD.ul
                              [ css [ "list-disc", "ml-4" ] ]
                              $ fa
                              # _mechanic
                              <. _trait
                              <. folded
                              #~ \t -> [ HD.li [] [ renderTrait icon t ] ]
                          ]
                      ]
                  ]
              ]
          ]
      ]

  renderFoes icon@{ foes } faction cat =
    let
      isCat = case cat of
        Mob -> is _Mob
        Foe -> is _Foe
        Elite -> is _Elite
        Legend -> is _Legend
    in
      HD.div
        [ css
            [ "grid"
            , if cat == Legend then "grid-cols-1"
              else "grid-cols-[repeat(auto-fit,minmax(min(300px,100%),1fr))]"
            , "gap-x-4"
            , "gap-y-6"
            ]
        ]
        $ foes
        # folded
        <. filtered (has (_faction <. only faction) && isCat)
        #~ pure
        <<< renderFoe icon
