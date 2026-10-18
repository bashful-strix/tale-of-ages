module ToA.Page.Encounter.View
  ( viewEncounterPage
  ) where

import ToA.Prelude

import CSS (backgroundColor)

import Data.Array (elem, length, nubBy, singleton)
import Data.Foldable (foldMap)
import Data.Function (on)
import Data.Lens
  ( (^.)
  , (^?)
  , elemOf
  , preview
  , sumOf
  , view
  , filtered
  , folded
  , has
  , is
  , takeBoth
  , to
  , traversed
  , _Just
  , _1
  , _2
  )
import Data.Lens.At (at)
import Data.Lens.Iso.Newtype (_Newtype)
import Data.Lens.Traversal (both)
import Data.Maybe (Maybe(..), fromMaybe)
import Data.Monoid (guard)

import Effect.Aff.Class (class MonadAff)

import Halogen as H
import Halogen.HTML as HD
import Halogen.HTML.CSS (style)
import Halogen.HTML.Events as HE
import Halogen.HTML.Properties as HP
import Halogen.Store.Connect (Connected, connect)
import Halogen.Store.Monad (class MonadStore)
import Halogen.Store.Select (selectAll)

import Routing.Duplex (print)

import Type.Proxy (Proxy(..))
import Web.UIEvent.MouseEvent (MouseEvent)

import ToA.Capability.Encounter (class Encounter, deleteEnc)
import ToA.Capability.Navigate (class Navigate, navigate)
import ToA.Data.Icon (Icon)
import ToA.Data.Route (Route(..), EncounterPath(..), routeCodec)
import ToA.Data.Store (Store, StoreAction)

import ToA.Data.Icon as I
import ToA.Data.Icon.Class (_class)
import ToA.Data.Icon.Colour (_colour, _value)
import ToA.Data.Icon.Encounter (Encounter)
import ToA.Data.Icon.Encounter
  ( _Active
  , _Reserve
  , _alias
  , _faction
  , _foes
  , _players
  , _notes
  , _state
  , _template
  ) as E
import ToA.Data.Icon.Name (Name(..), _name)

import ToA.Data.Icon.Foe.Class (_Scaled, _hp) as C
import ToA.Data.Icon.Foe.Faction (_encounter, _mechanic) as F
import ToA.Data.Icon.Foe.Job (FoeJob(..))
import ToA.Data.Icon.Foe.Job (_faction, _hp) as J

import ToA.Component.Encounter (exportEncounter, renderFoeEntry, renderTrait)
import ToA.Util.Html (css, hr)
import ToA.Util.Optic ((^::), (#~))
import ToA.Util.Style as S

foeByName :: Icon -> Name -> Maybe FoeJob
foeByName icon_ name =
  icon_ ^? I._foes <. folded <. filtered (_name `elemOf` name)

data Action
  = Receive (Connected Store Name)
  | Navigate Route (Maybe MouseEvent)
  | DeleteEnc Encounter

viewEncounterPage
  :: ∀ q o m
   . MonadAff m
  => MonadStore StoreAction Store m
  => Encounter m
  => Navigate m
  => H.Component q Name o m
viewEncounterPage =
  connect selectAll $ H.mkComponent
    { initialState: deriveState
    , render
    , eval: H.mkEval H.defaultEval
        { handleAction = act
        , receive = pure <<< Receive
        }
    }
  where
  deriveState { context: { encounters, icon }, input } =
    { icon, enc: encounters ^. at input }

  act = case _ of
    Receive update -> H.put $ deriveState update
    Navigate r e -> navigate r e
    DeleteEnc e -> do
      deleteEnc e
      navigate (Encounters Nothing) Nothing

  render { icon, enc } =
    let
      entries = enc ^:: _Just <. E._foes <. folded <.
        takeBoth identity (_name <. to (foeByName icon))

    in
      HD.div
        [ css [ "flex", "flex-col", "grow", "gap-2" ] ]
        [ HD.div
            [ css
                [ "flex"
                , "items-center"
                , "gap-x-2"
                , "border-b"
                , "rounded"
                ]
            ] $ enc # foldMap \e ->
            [ HD.a
                [ css S.button
                , HP.href $ print routeCodec
                    (Encounters $ Just $ CombatEnc $ e ^. _name)
                , HE.onClick
                    $ Navigate (Encounters $ Just $ CombatEnc $ e ^. _name)
                    <<< pure
                ]
                [ HD.text "Combat" ]

            , HD.div
                [ css [ "flex", "grow" ] ]
                [ HD.h2
                    [ css [ "font-bold" ] ]
                    [ HD.text $ e ^. _name <<< _Newtype ]
                ]

            , HD.button
                [ css S.button
                , HP.type_ HP.ButtonButton
                , HE.onClick \_ -> DeleteEnc e
                ]
                [ HD.text "Delete" ]

            , HD.a
                [ css S.button
                , HP.href $ print routeCodec
                    (Encounters $ Just $ EditEnc $ e ^. _name)
                , HE.onClick
                    $ Navigate (Encounters $ Just $ EditEnc $ e ^. _name)
                    <<< pure
                ]
                [ HD.text "Edit" ]

            , HD.slot_ (Proxy :: _ "exportEnc") unit (exportEncounter [] [] e)
                unit
            ]

        , HD.div
            [ css
                [ "flex"
                , "flex-col"
                , "sm:flex-row"
                , "overflow-hidden"
                , "gap-x-4"
                , "gap-y-2"
                ]
            ]
            [ HD.div
                [ css
                    [ "flex"
                    , "flex-col"
                    , "flex-1"
                    , "shrink-0"
                    , "sm:min-w-3xs"
                    , "sm:max-w-xs"
                    , "max-h-fit"
                    , "sm:max-h-none"
                    , "overflow-y-auto"
                    , "gap-2"
                    ]
                ] $ join
                [ [ HD.div
                      [ css [ "flex", "justify-between" ] ]
                      [ HD.span
                          [ css [ "font-bold" ] ]
                          [ HD.text "Players: " ]

                      , HD.span []
                          [ HD.text $ fromMaybe "-" $ enc ^? _Just <. E._players
                              <. to show
                          ]
                      ]
                  ]

                , [ HD.div
                      [ css [ "flex", "justify-between" ] ]
                      [ HD.span
                          [ css [ "font-bold" ] ]
                          [ HD.text "Budget: " ]

                      , HD.div
                          [ css [ "flex", "space-x-4" ] ]
                          let
                            budget = enc # sumOf
                              (_Just <. E._players <. to (_ + 2))
                            total = entries # sumOf
                              ( folded <. takeBoth (_1 <. E._state) _2
                                  <. to case _ of
                                    _ /\ Just (Legend _) -> budget
                                    s /\ Just (Elite _) -> 2 * length s
                                    s /\ Just (Foe _) -> 1 * length s
                                    _ /\ Just (Mob _) -> 1
                                    _ -> 0
                              )
                          in
                            [ HD.span
                                [ css $ guard (total > budget)
                                    [ "text-orange-500" ]
                                ]
                                [ HD.text $ show total ]
                            , HD.span [] [ HD.text "|" ]
                            , HD.span [] [ HD.text $ show budget ]
                            ]
                      ]
                  ]

                , [ hr ]

                , let
                    ef =
                      entries
                        ^. folded
                          <. takeBoth
                            (_1 <. E._faction <. _Just <. to singleton)
                            (_2 <. _Just <. J._faction <. to singleton)
                          <. both
                    em =
                      icon.factions
                        ^. folded
                          <. filtered (view _name >>> elem ~$ ef)
                          <. F._mechanic
                          <. F._encounter
                  in
                    guard (length em > 0) $
                      [ HD.h3
                          [ css [ "font-bold" ] ]
                          [ HD.text "Faction Mechanics" ]
                      , HD.div [] $ renderTrait icon <$> em
                      , hr
                      ]

                , guard (enc # has (_Just <. E._notes <. folded)) $
                    [ HD.h3 [ css [ "font-bold" ] ] [ HD.text "Notes" ]
                    , HD.div [] [ HD.text $ enc ^. _Just <. E._notes <. folded ]
                    , hr
                    ]

                , [ HD.h3 [ css [ "font-bold" ] ] [ HD.text "Foes" ]
                  , HD.div
                      [ css [ "space-y-4" ] ]
                      $ entries
                      # traversed
                      <. filtered (has (_1 <. E._Active))
                      #~ foldMap (renderFoeSummary icon) enc
                  ]

                , guard
                    ( enc # has
                        (_Just <. E._foes <. folded <. filtered (is E._Reserve))
                    )
                    [ hr
                    , HD.h3 [ css [ "font-bold" ] ] [ HD.text "Reserves" ]
                    , HD.div
                        [ css [ "space-y-4" ] ]
                        $ entries
                        # traversed
                        <. filtered (has (_1 <. E._Reserve))
                        #~ foldMap (renderFoeSummary icon) enc
                    ]
                ]

            , HD.div
                [ css [ "sm:hidden" ] ]
                [ HD.hr [ css [ "my-1", "text-sky-800" ] ] ]

            , HD.div
                [ css
                    [ "flex-2"
                    , "grid"
                    , "grid-cols-[repeat(auto-fit,minmax(min(300px,100%),1fr))]"
                    , "gap-x-4"
                    , "gap-y-6"
                    , "overflow-y-scroll"
                    ]
                ]
                $ entries
                # nubBy (compare `on` view _2)
                >>> foldMap (renderFoeEntry icon)
            ]
        ]

  renderFoeSummary { colours, foeClasses } enc (fe /\ foe) =
    let
      purple = colours
        ^? traversed <. filtered (view _name >>> eq (Name "Purple")) <. _value
      colour = colours
        ^? folded <. filtered (preview _name >>> eq (foe ^? _Just <. _colour))
          <. _value

      cls = foeClasses
        ^? traversed <. filtered (preview _name >>> eq (foe ^? _Just <. _class))

    in
      fe # E._state <. traversed #~ \_ -> pure $
        HD.div
          [ css S.surface ]
          [ HD.div
              [ css $ S.surfaceBar <> [ "flex", "flex-wrap", "justify-between" ]
              ] $ join
              [ [ HD.div
                    [ css [ "flex", "items-center", "gap-x-1" ] ] $ join
                    [ fe # E._template <. _Just <. _Newtype #~ \tn -> pure $
                        HD.span
                          [ css [ "text-white", "font-bold" ]
                          , style $ fromMaybe (pure unit)
                              $ backgroundColor
                              <$> purple
                          ]
                          [ HD.text tn ]

                    , fe # E._faction <. _Just <. _Newtype #~ \fn -> pure $
                        HD.span
                          [ css [ "text-white", "font-bold" ]
                          , style $ fromMaybe (pure unit)
                              $ backgroundColor
                              <$> purple
                          ]
                          [ HD.text fn ]

                    , [ HD.div
                          [ css [ "font-bold", "text-white" ]
                          , style $ fromMaybe (pure unit)
                              $ backgroundColor
                              <$> colour
                          ]
                          [ HD.text $ fe ^. _name <. _Newtype ]
                      ]
                    ]
                ]

              , fe # E._alias <. _Just #~ \fa -> pure $
                  HD.span
                    [ css [ "mx-2", "italic" ] ]
                    [ HD.text fa ]
              ]

          , HD.div
              [ css [ "flex", "justify-between" ] ]
              [ HD.span
                  [ css [ "font-bold" ] ]
                  [ HD.text "Budget: " ]

              , HD.div
                  [ css [ "flex" ] ]
                  [ let
                      renderBudget name cost =
                        HD.div
                          [ css [ "flex", "space-x-4" ] ]
                          [ HD.span [] [ HD.text name ]
                          , HD.span [] [ HD.text "|" ]
                          , HD.span [] [ HD.text cost ]
                          ]
                    in
                      case foe of
                        Nothing -> HD.text "-"
                        Just (Legend _) -> renderBudget "Legend" "∞"
                        Just (Elite _) -> renderBudget "Elite" "2"
                        Just (Foe _) -> renderBudget "Foe" "1"
                        Just (Mob _) -> renderBudget "Mob" "1"
                  ]
              ]

          , HD.div
              [ css [ "flex", "justify-between" ] ]
              [ HD.span
                  [ css [ "font-bold" ] ]
                  [ HD.text "HP: " ]

              , HD.div
                  [ css [ "flex" ] ]
                  [ HD.div
                      [ css [ "text-right" ] ]
                      [ let
                          max_ = (foe ^? _Just <. J._hp <. _Just)
                            <|> (cls ^? _Just <. C._hp)
                          max =
                            if cls # has (_Just <. C._Scaled) then max_ *
                              (enc ^? E._players)
                            else max_
                        in
                          HD.text $ max ^. _Just <. to show
                      ]
                  ]
              ]
          ]
