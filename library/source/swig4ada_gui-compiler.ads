with
     swig4ada_GUI.Filenames,

     ada.Calendar,
     ada.Containers.indefinite_Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Compiler
--
-- Plans how to check that a binding which swig4ada has written compiles: its wrapper file,
-- by gcc or g++, and its specs, with '-gnatc', by gprbuild on a project which is made for them
-- in a folder of its own. The commands are for 'Generator.run'.
--
is
   type Plan is
      record
         Wrapper  : ada.Strings.unbounded.unbounded_String;     -- The full name of the wrapper file.
         Switches : Filenames.Vector;                           -- Those which its compiler is given, of the options of swig4ada.
         is_CPP   : Boolean := False;

         Specs    : Filenames.Vector;                           -- The simple names of the specs which the run wrote,
         Folders  : Filenames.Vector;                           -- and where they, the specs of the imported modules and
      end record;                                               -- the support packages are, in that order.


   function to_Plan (Filename : in String;
                     Options  : in String;
                     Messages : in String;
                     Since    : in ada.Calendar.Time;
                     Support  : in String) return Plan;
   --
   -- For the binding which swig4ada wrote of the interface file, given the Options, when run
   -- at the time Since, and whose Messages these are. The Support is the folder of the support
   -- packages.
   --
   -- The specs are those of the packages which the Messages tell of creating, and of their
   -- children, which have been written since the run began, as others may be left in the
   -- folder from an earlier one.
   --
   -- The modules are those which the interface file imports by their interface files
   -- ('%import "foo.i"'). Their specs are found by the options remembered for each.
   --
   -- Raises the exceptions of ada.IO_Exceptions, when the interface file can not be read.


   function wrapper_Name (Filename : in String;   Options : in String) return String;
   --
   -- The full name of the wrapper file which swig4ada writes for the interface file, as the
   -- Options give it ('-o'), else beside the interface file, even where they give a folder
   -- for the specs.

   function specs_Folder (Filename : in String;   Options : in String) return String;
   --
   -- Where swig4ada writes the specs, as the Options give it ('-outdir'), else the folder of
   -- the interface file.


   function project_Text (the_Plan : in Plan) return String;
   --
   -- That of the project which compiles the specs.


   package Command_Vectors is new ada.Containers.indefinite_Vectors (Positive, String);
   subtype Command_Vector  is     Command_Vectors.Vector;

   function Commands (the_Plan : in Plan;   Project : in String) return Command_Vector;
   --
   -- Those which compile the wrapper and then the specs, by the Project, whose folder they are
   -- to be run in. Each is run with 'LC_ALL=C', as their messages are read.


   function Errors_in   (Output : in String;   Folder : in String) return String;
   --
   -- The messages of the compilers in the Output of the Commands, each once, though an error in
   -- a spec is told again of every spec which uses it. The names of files in the Folder are
   -- made relative to it, and the lines which only tell which files failed are left out.

   function error_Count (Errors : in String) return Natural;
   --
   -- Of the lines of Errors which tell of one.

   function check_Folder return String;
   --
   -- A folder for the project and what the compilers write, of this process alone.


end swig4ada_GUI.Compiler;
