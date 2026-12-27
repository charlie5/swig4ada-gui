with
     swig4ada_GUI.Counts,
     swig4ada_GUI.Filenames,

     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Bound
--
-- The subprograms which the specs of a binding declare, so as to tell what a change of the
-- interface file gained and lost: fewer warnings need not mean more is bound, as an '%ignore'
-- silences a warning by leaving its function out.
--
is
   type Set is private;
   --
   -- Of the subprograms, how many there are of each name ('json_c.Value.asString'), as an
   -- overload is another of the same name.

   no_Set : constant Set;
   --
   -- That of no run, as before the first.

   function Subprograms_in (Spec : in String) return Set;
   --
   -- Those which the visible part of the Spec declares, the text of one which swig4ada wrote,
   -- named within its package. Its private part has but what the visible part needs, as the
   -- imports of overloads and their renamings. Not those of a package within it, nor one which
   -- takes or returns a string of Ada: with '-thicken', swig4ada gives each subprogram which
   -- takes or returns a string of C or of C++ a form, of its name, which takes and returns a
   -- string of Ada ('standard.String' and the like), and a spec a package 'Text', of the
   -- strings of its constants and members as strings of Ada, and 'Forge', of the forms of its
   -- constructors, which bind nothing more of the library, so that a run with the option would
   -- else seem to gain subprograms, and one without it to lose them. A spec without the option
   -- names no 'standard.'. Nor a place holder ('unbound_virtual_1'), by which swig4ada holds
   -- the place of a virtual function which it does not bind, as it binds nothing, and since
   -- swig4ada f0cc6edc each class which declares a pure such function overrides it, so that a
   -- run would seem to gain one for each, and a fix which binds the function to lose them.

   function declared_At (Spec : in String;   Subprogram : in String) return Natural;
   --
   -- The line of the visible part of the Spec which begins the declaration of the first of the
   -- Subprogram's overloads ('shapes.Circle.scale'), else zero. Its case is not minded, as Ada's
   -- is not.

   function spec_Name (Subprogram : in String) return String;
   --
   -- The simple name of the spec of the package of the Subprogram, as swig4ada names it
   -- ('shapes.Circle.scale' is of 'shapes-circle.ads'), else "" where it has no package.

   function Subprograms_of (Specs : in Filenames.Vector) return Set;
   --
   -- Of the files, by their full names.
   --
   -- Raises the exceptions of ada.IO_Exceptions, when one can not be read.

   function Image  (of_Set : in Set)    return String;
   function to_Set (Image  : in String) return Set;
   --
   -- The text of a Set which is known, by which it is kept from one session of the GUI to the
   -- next: a line for each name, of how many there are, a tab and the name.


   type Loss is
      record
         Name : ada.Strings.unbounded.unbounded_String;
         Lost : Positive;                                  -- How many of its overloads,
         Had  : Positive;                                  -- of those which the run before had.
      end record;

   package Loss_Vectors is new ada.Containers.Vectors (Positive, Loss);

   type Gain is
      record
         Name   : ada.Strings.unbounded.unbounded_String;
         Gained : Positive;                                  -- How many of its overloads,
         Has    : Positive;                                  -- of those which the run has.
      end record;

   package Gain_Vectors is new ada.Containers.Vectors (Positive, Gain);

   type Change is
      record
         is_Compared : Boolean := False;       -- There was a run before.
         Count       : Natural := 0;           -- The subprograms of a run,
         Gained      : Natural := 0;           -- how many more of a name it has than the run before,
         Lost        : Natural := 0;           -- how many fewer,
         Losses      : Loss_Vectors.Vector;    -- and of which, in the order of their names,
         Gains       : Gain_Vectors.Vector;    -- as of those gained.
      end record;

   function compared (Now : in Set;   Before : in Set) return Change;

   function Note (the_Change : in Change) return String;
   --
   -- As '1204 subprograms: 14 gained since the run before, and 2 lost, which the messages list',
   -- of which 'lost_Messages' are the list.

   function lost_Messages (the_Change : in Change;   Most : in Positive := 100) return String;
   --
   -- A line for each subprogram which is lost, as 'Lost since the run before: json_c.Value.asString',
   -- with its end, but for the Most of them. A line tells how many more there are.

   function lost_Name (Message : in String) return String;
   --
   -- That of the subprogram which a line of 'lost_Messages' tells of, or "" where the Message
   -- is not one, or tells how many more there are.

   function gained_Messages (the_Change : in Change;   Most : in Positive := 100) return String;
   function gained_Name     (Message    : in String)                             return String;
   --
   -- As of those lost, as 'Gained since the run before: json_c.Value.asString'.


   function cpp_Words (Name : in String) return Filenames.Vector;
   --
   -- What C++ may name what swig4ada names Name, a simple name, best first: as it is, without
   -- the 'the_' which swig4ada puts ahead of a reserved word of Ada ('the_at'), and without the
   -- 'a' which it puts beside an underscore where Ada allows none ('a_xmlEntity', 'FLAC_a_int32').

   function cpp_Names (Name : in String) return Filenames.Vector;
   --
   -- What C++ may name the subprogram of the Name ('shapes.Circle.scale'), best first, to look
   -- it up in the headers by. swig4ada names the package of a class after the class alone, but
   -- where two classes have one name, after their namespace or outer class too ('shapes.ogg_Track',
   -- of 'media::ogg::Track'), and puts the functions of no class in 'Binding'. A constructor is
   -- 'construct', or 'new_Item' where C++ makes the object. None is given for what has no
   -- declaration of its own: a destructor ('destruct', 'destruct_0', 'delete'), an operator,
   -- or a function which must not be called ('unbound_virtual_1').



private

   package count_Maps renames Counts.Maps;

   type Set is
      record
         is_Known : Boolean := False;
         Counts   : count_Maps.Map;
         Total    : Natural := 0;
      end record;

   no_Set : constant Set := (others => <>);

end swig4ada_GUI.Bound;
