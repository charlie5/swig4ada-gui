with
     GNAT.OS_Lib,
     ada.Strings.unbounded;

private
with
     GNAT.Expect;


package swig4ada_GUI.Generator
--
-- Runs swig4ada on an interface file, as a process of its own, so that the GUI may still
-- be used while it works. Other programs, such as the compilers which check the binding,
-- are run in the same way.
--
is
   type Item is tagged limited private;

   not_Found : exception;


   --------------
   --- Attributes
   --

   function is_Running  (Self : in Item) return Boolean;

   function exit_Status (Self : in Item) return Integer;
   --
   -- The exit status of the latest run to end, zero being a success.


   --------------
   --- Operations
   --

   procedure start  (Self : in out Item;   Filename : in String;
                                           Options  : in String);
   --
   -- Runs swig4ada in the folder of the interface file, so the binding is written there
   -- and any relative path in the Options is taken from there.
   --
   -- Raises not_Found when swig4ada is not on the PATH.


   procedure run    (Self : in out Item;   Command   : in String;
                                           in_Folder : in String);
   --
   -- Runs the Command, a program with its arguments, written as for 'to_Arguments'.
   --
   -- Raises not_Found when the program is not on the PATH.

   procedure gather (Self : in out Item;   Output : out ada.Strings.unbounded.unbounded_String);
   --
   -- Gives what swig4ada has put out since the last gathering, without waiting for more.
   -- The end of the run is noticed here, after which 'is_Running' is False.

   procedure stop   (Self : in out Item);
   --
   -- Kills the run, if there is one.


   function library_Folder return String;
   --
   -- Where swig4ada has its library, as it tells it ('swig4ada -swiglib', which heeds SWIG_LIB),
   -- or "" when it can not be run. This run is waited for, as it takes but a moment.


   function to_Arguments (Options : in String) return GNAT.OS_Lib.Argument_List;
   --
   -- Divides the Options at their spaces, as a shell does: a space which is within quotes,
   -- or which follows a backslash, is a part of its argument. GNAT.OS_Lib has a function
   -- for this, but it leaves the quotes in the arguments.
   --
   -- The arguments are the caller's to free.

   function to_Option (Argument : in String) return String;
   --
   -- Puts the Argument in quotes where it needs them, for use among the Options.



private

   type Item is tagged limited
      record
         Process : GNAT.Expect.Process_Descriptor;
         Running : Boolean := False;
         Status  : Integer := 0;
      end record;


end swig4ada_GUI.Generator;
