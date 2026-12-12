with
     ada.Strings.unbounded;

private
with
     ada.Containers.Vectors;


package swig4ada_GUI.History
--
-- Records the edits made to a text, so that they may be undone and redone.
--
-- The edits are gathered into steps, which are undone as one. A word which is typed, or a
-- run of characters rubbed out, is one step.
--
is
   type Item is tagged limited private;

   type edit_Kind is (Insertion, Deletion);

   type Edit is
      record
         Kind   : edit_Kind;
         Offset : Natural;                                    -- How many characters of the text are before the edit.
         Text   : ada.Strings.unbounded.unbounded_String;     -- What is inserted or deleted, as UTF-8.
      end record;

   function Length (Self : in Edit) return Natural;
   --
   -- How many characters are inserted or deleted, rather than bytes.


   type Replacement is
      record
         Offset  : Natural;                                    -- How many characters of the text are ahead of the span which differs,
         Deleted : Natural;                                    -- how many it has of the old text,
         Text    : ada.Strings.unbounded.unbounded_String;     -- and what the new text has in their place, as UTF-8.
      end record;

   function Difference (old_Text : in String;   new_Text : in String) return Replacement;
   --
   -- The least span of the old_Text which, replaced, makes it the new_Text: what both begin
   -- and end with is left as it is, so that the cursor there keeps its place, as when the file
   -- is read again after another program changed it. Both are UTF-8, and the span is of whole
   -- characters. Nothing differs where the Replacement deletes and inserts nothing.


   --------------
   --- Attributes
   --

   function can_Undo (Self : in Item) return Boolean;
   function can_Redo (Self : in Item) return Boolean;

   function is_Saved (Self : in Item) return Boolean;
   --
   -- True when the text is as it was when last marked as saved.


   --------------
   --- Operations
   --

   procedure clear      (Self : in out Item);
   --
   -- Forgets every edit. The text is taken to be saved.

   procedure mark_Saved (Self : in out Item);

   procedure begin_Step (Self : in out Item);
   procedure end_Step   (Self : in out Item);
   --
   -- The edits added between these make one step.

   procedure add  (Self : in out Item;   new_Edit : in Edit);
   --
   -- Any edits which have been undone are forgotten. An edit added outside of a step makes
   -- a step of its own.

   procedure undo (Self : in out Item;   apply : not null access procedure (the_Edit : in Edit));
   procedure redo (Self : in out Item;   apply : not null access procedure (the_Edit : in Edit));
   --
   -- Calls 'apply' with each edit which must be made to the text, in order, to undo the
   -- latest step or to redo the step last undone. Does nothing where there is none.



private

   type recorded_Edit is
      record
         Edit       : History.Edit;
         is_Typed   : Boolean;     -- Made a character at a time.
         is_Further : Boolean;     -- Belongs to the same step as the edit before it.
      end record;

   package edit_Vectors is new ada.Containers.Vectors (Positive, recorded_Edit);
   subtype edit_Vector  is     edit_Vectors.Vector;


   Unreachable : constant := -1;

   type Item is tagged limited
      record
         Edits     : edit_Vector;
         Done      : Natural := 0;         -- How many of the edits are in the text. Those after have been undone.
         Saved     : Integer := 0;         -- How many were when it was saved, or Unreachable when those edits are forgotten.

         in_Step   : Boolean := False;
         step_Size : Natural := 0;         -- How many edits the step being made has so far.
      end record;


end swig4ada_GUI.History;
